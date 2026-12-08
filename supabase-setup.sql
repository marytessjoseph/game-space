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
