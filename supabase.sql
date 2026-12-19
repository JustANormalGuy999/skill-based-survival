-- Run in the Supabase dashboard: SQL Editor → New query → paste → Run.
-- Safe to run again after the file changes; saved times are kept.

create table if not exists public.players (
  id         uuid primary key,
  secret     uuid not null,
  name       text not null check (char_length(name) between 1 and 16),
  color      text not null check (char_length(color) <= 20),
  hat        text not null check (char_length(hat) <= 20),
  trail      text not null check (char_length(trail) <= 20),
  best       numeric(8,2) not null check (best >= 0 and best < 3600),
  updated_at timestamptz not null default now()
);

create index if not exists players_best_idx on public.players (best desc);

-- A best of 0 means the player has claimed a name but not set a time yet.
alter table public.players drop constraint if exists players_best_check;
alter table public.players add constraint players_best_check check (best >= 0 and best < 3600);

-- Names are unique, ignoring capitals. Any existing repeats get a number added;
-- the player with the best time keeps the plain name.
update public.players p
set name = left(p.name, 11) || '-' || left(p.id::text, 4)
from (
  select id, row_number() over (partition by lower(name) order by best desc, updated_at) as n
  from public.players
) d
where d.id = p.id and d.n > 1;

create unique index if not exists players_name_key on public.players (lower(name));

-- Admins are marked by hand in the dashboard. The game cannot set this.
alter table public.players add column if not exists is_admin boolean not null default false;

-- No direct table access: the game only goes through the two functions below.
alter table public.players enable row level security;
revoke all on public.players from anon, authenticated;

-- Saves a player's name, look and best time, and returns their rank.
-- The secret stops one player from overwriting another player's row.
create or replace function public.save_player(
  p_id uuid, p_secret uuid, p_name text,
  p_color text, p_hat text, p_trail text, p_best numeric
) returns integer
language plpgsql security definer set search_path = public
as $$
declare
  my_best numeric;
begin
  insert into players as p (id, secret, name, color, hat, trail, best)
  values (p_id, p_secret, trim(p_name), p_color, p_hat, p_trail, p_best)
  on conflict (id) do update
    set name = excluded.name, color = excluded.color, hat = excluded.hat,
        trail = excluded.trail, best = greatest(p.best, excluded.best),
        updated_at = now()
    where p.secret = excluded.secret
  returning p.best into my_best;

  if my_best is null then
    raise exception 'wrong secret';
  end if;

  if my_best = 0 then
    return null;  -- name claimed, no place yet
  end if;

  return (select count(*) + 1 from players where best > my_best);
exception
  when unique_violation then
    raise exception 'name taken';
end;
$$;

create or replace function public.top_players()
returns table (id uuid, name text, color text, hat text, trail text, best numeric)
language sql stable security definer set search_path = public
as $$
  select p.id, p.name, p.color, p.hat, p.trail, p.best
  from players p
  where p.best > 0
  order by p.best desc, p.updated_at
  limit 20;
$$;

grant execute on function public.save_player(uuid, uuid, text, text, text, text, numeric) to anon;
grant execute on function public.top_players() to anon;

-- True only for an admin's own id and secret. Every future admin action must
-- make this same check inside the database, not just in the game.
create or replace function public.is_admin(p_id uuid, p_secret uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from players where id = p_id and secret = p_secret and is_admin);
$$;

grant execute on function public.is_admin(uuid, uuid) to anon;
