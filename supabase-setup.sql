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
