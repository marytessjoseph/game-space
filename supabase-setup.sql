-- Game Space: run this once in Supabase → SQL Editor.
-- It creates the table that stores each player's saved game for every game.
create table if not exists public.saves (
  user_id    uuid not null references auth.users on delete cascade,
  game       text not null,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, game)
);
alter table public.saves enable row level security;
drop policy if exists "Players manage their own saves" on public.saves;
create policy "Players manage their own saves" on public.saves
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- ===== Feedback channel (added Dec 2026) =====
-- Everyone can read the channel and post feedback. Only team accounts listed in "admins" can reply.
create table if not exists public.feedback (
  id         uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id    uuid references auth.users on delete set null default auth.uid(),
  author     text not null default 'Guest',
  game       text not null default 'general',
  message    text not null check (char_length(message) between 3 and 2000),
  status     text not null default 'open' check (status in ('open','fixed','planned','different','thanks')),
  reply      text,
  replied_at timestamptz
);
alter table public.feedback enable row level security;
create table if not exists public.admins (user_id uuid primary key references auth.users on delete cascade);
alter table public.admins enable row level security;
drop policy if exists "Team members can see themselves" on public.admins;
create policy "Team members can see themselves" on public.admins for select using (auth.uid() = user_id);
drop policy if exists "Anyone can read feedback" on public.feedback;
create policy "Anyone can read feedback" on public.feedback for select using (true);
drop policy if exists "Anyone can post feedback" on public.feedback;
create policy "Anyone can post feedback" on public.feedback for insert
  with check (status = 'open' and reply is null and replied_at is null and (user_id is null or user_id = auth.uid()));
drop policy if exists "Team can reply" on public.feedback;
create policy "Team can reply" on public.feedback for update
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));
-- Make your own account a team member (change YOUR_USERNAME to the username you sign in with):
-- Let the app (signed-in players and guests) use the tables
grant usage on schema public to anon, authenticated;
grant select, insert on public.feedback to anon, authenticated;
grant update on public.feedback to authenticated;
grant select on public.admins to authenticated;
-- insert into public.admins (user_id) select id from auth.users where email = 'YOUR_USERNAME@players.gamespace.app';


-- ===== Star ratings (added Dec 2026) =====
-- After sending feedback, players rate the game it was about (1-5 stars).
create table if not exists public.ratings (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  user_id     uuid references auth.users on delete set null default auth.uid(),
  game        text not null default 'general',
  stars       smallint not null check (stars between 1 and 5),
  feedback_id uuid references public.feedback on delete set null
);
alter table public.ratings enable row level security;
drop policy if exists "Anyone can read ratings" on public.ratings;
create policy "Anyone can read ratings" on public.ratings for select using (true);
drop policy if exists "Anyone can rate" on public.ratings;
create policy "Anyone can rate" on public.ratings for insert with check (user_id is null or user_id = auth.uid());
grant select, insert on public.ratings to anon, authenticated;
-- ===== Feedback: edit and delete (added Dec 2026) =====
-- People can edit or delete their own feedback (signed in, or the same device as a guest).
-- Team accounts in "admins" can delete anyone's. Old feedback is kept.
create extension if not exists pgcrypto with schema extensions;
alter table public.feedback add column if not exists edit_hash text;
alter table public.feedback add column if not exists edited_at timestamptz;
create or replace function public.fb_can_change(p_id uuid, p_key text) returns boolean
language sql stable security definer set search_path = public, extensions as $$
  select exists (select 1 from public.feedback f where f.id = p_id and (
       (auth.uid() is not null and f.user_id = auth.uid())
    or (p_key is not null and f.edit_hash is not null and f.edit_hash = encode(extensions.digest(p_key, 'sha256'), 'hex'))
    or exists (select 1 from public.admins a where a.user_id = auth.uid())))
$$;
create or replace function public.fb_edit(p_id uuid, p_message text, p_game text default null, p_key text default null) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not public.fb_can_change(p_id, p_key) then raise exception 'Not allowed'; end if;
  if char_length(trim(coalesce(p_message, ''))) not between 3 and 2000 then raise exception 'Message must be 3 to 2000 characters'; end if;
  update public.feedback set message = trim(p_message), game = coalesce(nullif(p_game, ''), game), edited_at = now() where id = p_id;
end $$;
create or replace function public.fb_delete(p_id uuid, p_key text default null) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not public.fb_can_change(p_id, p_key) then raise exception 'Not allowed'; end if;
  delete from public.feedback where id = p_id;
end $$;
revoke all on function public.fb_can_change(uuid, text) from public, anon, authenticated;
grant execute on function public.fb_edit(uuid, text, text, text), public.fb_delete(uuid, text) to anon, authenticated;

-- ===== "Looking into it" status (added Dec 2026) =====
-- Means the team promised to resolve it; Claude reminds Tez if it isn't resolved within 24 hours of the reply.
alter table public.feedback drop constraint if exists feedback_status_check;
alter table public.feedback add constraint feedback_status_check check (status in ('open','looking','fixed','planned','different','thanks'));

-- ===== Admin management page (added Dec 2026) =====
-- One secure function the app calls to show the admin page. Only accounts in public.admins get data;
-- everyone else gets an error. It returns counts, what's new since a time, and the player list.
create or replace function public.admin_overview(p_since timestamptz default null)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare res jsonb; since timestamptz := coalesce(p_since, now() - interval '7 days');
begin
  if not exists (select 1 from public.admins a where a.user_id = auth.uid()) then
    raise exception 'Admins only';
  end if;
  select jsonb_build_object(
    'now', now(),
    'accounts', (select count(*) from auth.users u where not coalesce(u.is_anonymous,false)),
    'guests', (select count(*) from auth.users u where coalesce(u.is_anonymous,false)),
    'new_today', (select count(*) from auth.users u where u.created_at > now() - interval '1 day'),
    'new_week', (select count(*) from auth.users u where u.created_at > now() - interval '7 days'),
    'active_today', (select count(*) from auth.users u where u.last_sign_in_at > now() - interval '1 day' or coalesce(u.raw_user_meta_data->>'last_seen','') >= to_char(now() at time zone 'utc','YYYY-MM-DD')),
    'active_week', (select count(*) from auth.users u where u.last_sign_in_at > now() - interval '7 days' or coalesce(u.raw_user_meta_data->>'last_seen','') >= to_char((now() - interval '7 days') at time zone 'utc','YYYY-MM-DD')),
    'since', since,
    'new_users_since', (select count(*) from auth.users u where u.created_at > since),
    'new_feedback_since', (select count(*) from public.feedback f where f.created_at > since),
    'new_ratings_since', (select count(*) from public.ratings r where r.created_at > since),
    'feedback_waiting', (select count(*) from public.feedback f where f.reply is null),
    'avg_rating', (select round(avg(stars)::numeric,1) from public.ratings),
    'ratings', (select count(*) from public.ratings),
    'ratings_unlinked', (select count(*) from public.ratings r where r.user_id is null),
    'by_game', coalesce((select jsonb_object_agg(q.game, jsonb_build_object('avg', q.a, 'n', q.n)) from (select r.game, round(avg(r.stars)::numeric,1) a, count(*) n from public.ratings r group by r.game) q), '{}'::jsonb),
    'users', coalesce((select jsonb_agg(x order by x->>'created_at' desc) from (
       select jsonb_build_object(
         'id', u.id,
         'login', case when coalesce(u.is_anonymous,false) then null
                       when u.email like '%@players.gamespace.app' then split_part(u.email,'@',1)
                       else u.email end,
         'name', coalesce(u.raw_user_meta_data->>'name', u.raw_user_meta_data->>'full_name'),
         'type', case when coalesce(u.is_anonymous,false) then 'guest'
                      when u.email like '%@players.gamespace.app' then 'username'
                      else coalesce(u.raw_app_meta_data->>'provider','email') end,
         'created_at', u.created_at,
         'last_seen', greatest(u.last_sign_in_at, case when (u.raw_user_meta_data->>'last_seen') ~ '^\d{4}-\d{2}-\d{2}$' then (u.raw_user_meta_data->>'last_seen')::date::timestamptz end),
         'plays', (select coalesce(sum(case when jsonb_typeof(g.value->'p')='number' then (g.value->>'p')::numeric else 0 end),0) from jsonb_each(case when jsonb_typeof(u.raw_user_meta_data->'stats'->'g')='object' then u.raw_user_meta_data->'stats'->'g' else '{}'::jsonb end) g),
         'admin', exists (select 1 from public.admins a where a.user_id = u.id),
         'rated', (select jsonb_object_agg(q.game, q.stars) from (select distinct on (r.game) r.game, r.stars from public.ratings r where r.user_id = u.id order by r.game, r.created_at desc) q),
         'stats', case when jsonb_typeof(u.raw_user_meta_data->'stats')='object' then u.raw_user_meta_data->'stats' else null end
       ) x from auth.users u order by u.created_at desc limit 1000) t), '[]'::jsonb)
  ) into res;
  return res;
end $$;
revoke all on function public.admin_overview(timestamptz) from public, anon;
grant execute on function public.admin_overview(timestamptz) to authenticated;

-- ===== Doodle: shared word rotation (added Dec 2026) =====
-- Every Doodle game, on any phone, takes the next words from one shared list per level,
-- so no word comes back in a level until every word in that level has been shown once.
create table if not exists public.doodle_rotation(
  level text primary key,
  pos   bigint not null default 0
);
alter table public.doodle_rotation enable row level security;
create or replace function public.doodle_take(p_level text, p_n int)
returns bigint language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  if p_level not in ('Easy','Medium','Hard','Pro') or p_n < 1 or p_n > 30 then
    raise exception 'bad request';
  end if;
  insert into public.doodle_rotation(level, pos) values (p_level, p_n)
  on conflict (level) do update set pos = public.doodle_rotation.pos + p_n
  returning pos into v;
  return v - p_n;
end $$;
revoke all on function public.doodle_take(text,int) from public;
grant execute on function public.doodle_take(text,int) to anon, authenticated;

-- ===== Account help (added Jan 2027) =====
-- "Forgot password or username?" on the sign-in screen sends requests here. Only admins can read them.
-- Admins can also set a new password for a player from the Admin page.
create table if not exists public.help_requests (
  id         uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  kind       text not null default 'password' check (kind in ('password','username')),
  login      text check (char_length(login) <= 120),
  name       text check (char_length(name) <= 60),
  contact    text not null check (char_length(contact) between 3 and 160),
  note       text check (char_length(note) <= 500),
  done       boolean not null default false
);
alter table public.help_requests enable row level security;
drop policy if exists "Anyone can ask for help" on public.help_requests;
create policy "Anyone can ask for help" on public.help_requests for insert with check (done = false);
drop policy if exists "Admins read help" on public.help_requests;
create policy "Admins read help" on public.help_requests for select
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()));
drop policy if exists "Admins update help" on public.help_requests;
create policy "Admins update help" on public.help_requests for update
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));
grant insert on public.help_requests to anon, authenticated;
grant select, update on public.help_requests to authenticated;

create or replace function public.admin_set_password(p_user uuid, p_password text)
returns void language plpgsql security definer set search_path = public, auth, extensions as $$
begin
  if not exists (select 1 from public.admins a where a.user_id = auth.uid()) then
    raise exception 'Admins only';
  end if;
  if char_length(coalesce(p_password,'')) < 6 then
    raise exception 'Password must be at least 6 characters';
  end if;
  update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now()
   where id = p_user;
  if not found then raise exception 'No such player'; end if;
end $$;
revoke all on function public.admin_set_password(uuid, text) from public, anon;
grant execute on function public.admin_set_password(uuid, text) to authenticated;
