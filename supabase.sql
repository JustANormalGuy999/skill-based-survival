-- Run this once in the Supabase dashboard: SQL Editor → New query → paste → Run.

create table if not exists public.players (
  id         uuid primary key,
  secret     uuid not null,
  name       text not null check (char_length(name) between 1 and 16),
  color      text not null check (char_length(color) <= 20),
  hat        text not null check (char_length(hat) <= 20),
  trail      text not null check (char_length(trail) <= 20),
  best       numeric(8,2) not null check (best > 0 and best < 3600),
  updated_at timestamptz not null default now()
);

create index if not exists players_best_idx on public.players (best desc);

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

  return (select count(*) + 1 from players where best > my_best);
end;
$$;

create or replace function public.top_players()
returns table (id uuid, name text, color text, hat text, trail text, best numeric)
language sql stable security definer set search_path = public
as $$
  select p.id, p.name, p.color, p.hat, p.trail, p.best
  from players p
  order by p.best desc, p.updated_at
  limit 20;
$$;

grant execute on function public.save_player(uuid, uuid, text, text, text, text, numeric) to anon;
grant execute on function public.top_players() to anon;
