-- Admin tools, chat, online players and live watching.
-- Run after supabase.sql and moderation.sql. Safe to run again.

alter table public.players
  add column if not exists banned    boolean not null default false,
  add column if not exists muted     boolean not null default false,
  add column if not exists gifts     text[]  not null default '{}',
  add column if not exists last_seen timestamptz not null default '2000-01-01',
  add column if not exists playing   boolean not null default false,
  add column if not exists run_time  numeric not null default 0,
  add column if not exists wipe      integer not null default 0,  -- bumps when an admin removes a time
  add column if not exists renamed   integer not null default 0;  -- bumps when an admin renames

create table if not exists public.effects (
  id         bigserial primary key,
  target     uuid,                 -- null means everyone
  kind       text not null,
  expires_at timestamptz not null
);

create table if not exists public.messages (
  id          bigserial primary key,
  created_at  timestamptz not null default now(),
  sender      uuid,
  sender_name text not null,
  kind        text not null,       -- chat, private, broadcast, shoutout
  body        text not null
);

-- one row: the admin's run while everyone is watching it
create table if not exists public.stream (
  id         integer primary key default 1 check (id = 1),
  live       boolean not null default false,
  host       uuid,
  seq        bigint not null default 0,
  frames     jsonb not null default '[]',
  updated_at timestamptz not null default now()
);

alter table public.effects  enable row level security;
alter table public.messages enable row level security;
alter table public.stream   enable row level security;
revoke all on public.effects, public.messages, public.stream from anon, authenticated;

-- ---------- scores ----------
drop function if exists public.save_player(uuid, uuid, text, text, text, text, numeric);
create or replace function public.save_player(
  p_id uuid, p_secret uuid, p_name text,
  p_color text, p_hat text, p_trail text, p_best numeric, p_wipe integer default 0
) returns integer
language plpgsql security definer set search_path = public
as $$
declare
  my_best numeric;
  gift_items constant text[] := array['wings','jester','vip','tiara','galaxy','confetti'];
begin
  if exists (select 1 from players where id = p_id and banned) then
    raise exception 'banned';
  end if;

  insert into players as p (id, secret, name, color, hat, trail, best)
  values (p_id, p_secret, trim(p_name), p_color, p_hat, p_trail, p_best)
  on conflict (id) do update
    set name = excluded.name, color = excluded.color, hat = excluded.hat, trail = excluded.trail,
        best = case when p_wipe >= p.wipe then greatest(p.best, excluded.best) else p.best end,
        updated_at = now()
    where p.secret = excluded.secret
  returning p.best into my_best;

  if my_best is null then
    raise exception 'wrong secret';
  end if;

  -- admin-only items can only be worn by people who were given them
  update players set
    color = case when color = any(gift_items) and not color = any(gifts) then 'blue' else color end,
    hat   = case when hat   = any(gift_items) and not hat   = any(gifts) then 'none' else hat end,
    trail = case when trail = any(gift_items) and not trail = any(gifts) then 'none' else trail end
  where id = p_id and not is_admin;

  if my_best = 0 then
    return null;
  end if;
  return (select count(*) + 1 from players where best > my_best and not banned);
exception
  when unique_violation then
    raise exception 'name taken';
end;
$$;

drop function if exists public.top_players();
create function public.top_players()
returns table (id uuid, name text, color text, hat text, trail text, best numeric, is_admin boolean)
language sql stable security definer set search_path = public
as $$
  select p.id, p.name, p.color, p.hat, p.trail, p.best, p.is_admin
  from players p
  where p.best > 0 and not p.banned
  order by p.best desc, p.updated_at
  limit 20;
$$;

-- ---------- called by every open game every couple of seconds ----------
create or replace function public.ping(
  p_id uuid, p_secret uuid, p_name text, p_color text, p_hat text, p_trail text,
  p_playing boolean, p_time numeric, p_after bigint
) returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  me players;
begin
  update players set last_seen = now(), playing = p_playing, run_time = p_time
  where id = p_id and secret = p_secret
  returning * into me;

  if not found then
    begin
      insert into players (id, secret, name, color, hat, trail, best, last_seen)
      values (p_id, p_secret, trim(p_name), p_color, p_hat, p_trail, 0, now())
      returning * into me;
    exception when unique_violation then
      raise exception 'name taken';
    end;
  end if;

  return jsonb_build_object(
    'admin', me.is_admin, 'banned', me.banned, 'gifts', to_jsonb(me.gifts),
    'wipe', me.wipe, 'renamed', me.renamed, 'name', me.name,
    'watch', exists (select 1 from stream s
                     where s.live and s.host <> me.id and s.updated_at > now() - interval '4 seconds'),
    'effects', coalesce((
      select jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind,
               'left', extract(epoch from e.expires_at - now())) order by e.id)
      from effects e
      where e.expires_at > now()
        and (e.target = me.id or (e.target is null and (not me.is_admin or e.kind = 'double')))
    ), '[]'::jsonb),
    'messages', coalesce((
      select jsonb_agg(to_jsonb(m) || jsonb_build_object('color', p.color, 'hat', p.hat, 'trail', p.trail) order by m.id)
      from (
        select id, sender, sender_name, kind, body,
               extract(epoch from now() - created_at) as age
        from messages
        where id > p_after and (kind <> 'private' or me.is_admin or sender = me.id)
        order by id desc limit 40
      ) m
      left join players p on p.id = m.sender
    ), '[]'::jsonb)
  );
end;
$$;

create or replace function public.send_chat(p_id uuid, p_secret uuid, p_body text, p_private boolean)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  me players;
  body_text text := trim(p_body);
begin
  select * into me from players where id = p_id and secret = p_secret;
  if not found then raise exception 'not signed in'; end if;
  if me.banned then raise exception 'banned'; end if;
  if me.muted then raise exception 'muted'; end if;
  if char_length(body_text) not between 1 and 120 then raise exception 'bad length'; end if;
  if exists (select 1 from messages where sender = p_id and created_at > now() - interval '1.5 seconds') then
    raise exception 'too fast';
  end if;
  if not me.is_admin and exists (
    select 1 from regexp_split_to_table(body_text, '\s+') as t(word) where is_bad_name(word)
  ) then
    raise exception 'blocked';
  end if;

  insert into messages (sender, sender_name, kind, body)
  values (p_id, me.name, case when p_private then 'private' else 'chat' end, body_text);
  delete from messages where created_at < now() - interval '1 day';
end;
$$;

-- ---------- watching the admin ----------
create or replace function public.stream_get()
returns jsonb
language sql stable security definer set search_path = public
as $$
  select jsonb_build_object('seq', s.seq, 'frames', s.frames,
           'name', p.name, 'color', p.color, 'hat', p.hat, 'trail', p.trail)
  from stream s join players p on p.id = s.host
  where s.live and s.updated_at > now() - interval '4 seconds';
$$;

create or replace function public.stream_push(p_id uuid, p_secret uuid, p_live boolean, p_frames jsonb)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  if not is_admin(p_id, p_secret) then raise exception 'not admin'; end if;
  insert into stream as s (id, live, host, seq, frames, updated_at)
  values (1, p_live, p_id, 1, p_frames, now())
  on conflict (id) do update
    set live = excluded.live, host = excluded.host, seq = s.seq + 1,
        frames = excluded.frames, updated_at = now();
end;
$$;

-- ---------- admin only ----------
create or replace function public.admin_players(p_id uuid, p_secret uuid)
returns jsonb
language plpgsql security definer set search_path = public
as $$
begin
  if not is_admin(p_id, p_secret) then raise exception 'not admin'; end if;
  return coalesce((
    select jsonb_agg(to_jsonb(x)) from (
      select id, name, best, banned, muted, playing, run_time,
             last_seen > now() - interval '10 seconds' as online
      from players
      order by (last_seen > now() - interval '10 seconds') desc, last_seen desc
      limit 100
    ) x
  ), '[]'::jsonb);
end;
$$;

create or replace function public.admin_action(
  p_id uuid, p_secret uuid, p_action text, p_target uuid, p_value text, p_seconds integer
) returns void
language plpgsql security definer set search_path = public
as $$
declare
  my_name text;
  their_name text;
begin
  if not is_admin(p_id, p_secret) then raise exception 'not admin'; end if;
  select name into my_name from players where id = p_id;
  select name into their_name from players where id = p_target;

  if p_action = 'effect' then
    delete from effects where expires_at < now();
    insert into effects (target, kind, expires_at)
    values (p_target, p_value, now() + make_interval(secs => least(greatest(p_seconds, 1), 3600)));
  elsif p_action = 'clear_effects' then
    delete from effects where id > 0;
  elsif p_action = 'broadcast' then
    insert into messages (sender, sender_name, kind, body) values (p_id, my_name, 'broadcast', left(p_value, 120));
  elsif p_action = 'shoutout' and their_name is not null then
    insert into messages (sender, sender_name, kind, body) values (p_id, my_name, 'shoutout', their_name);
  elsif p_action = 'delete_time' then
    update players set best = 0, wipe = wipe + 1 where id = p_target;
  elsif p_action = 'reset_board' then
    update players set best = 0, wipe = wipe + 1 where id is not null;
  elsif p_action = 'rename' then
    update players set name = trim(p_value), renamed = renamed + 1 where id = p_target;
  elsif p_action = 'ban' then
    update players set banned = true where id = p_target and not is_admin;
  elsif p_action = 'unban' then
    update players set banned = false where id = p_target;
  elsif p_action = 'mute' then
    update players set muted = true where id = p_target and not is_admin;
  elsif p_action = 'unmute' then
    update players set muted = false where id = p_target;
  elsif p_action = 'gift' then
    update players set gifts = array_append(array_remove(gifts, p_value), p_value) where id = p_target;
  elsif p_action = 'ungift' then
    update players set gifts = array_remove(gifts, p_value) where id = p_target;
  elsif p_action = 'delete_message' then
    delete from messages where id = p_value::bigint;
  end if;
end;
$$;

grant execute on function
  public.save_player(uuid, uuid, text, text, text, text, numeric, integer),
  public.top_players(),
  public.ping(uuid, uuid, text, text, text, text, boolean, numeric, bigint),
  public.send_chat(uuid, uuid, text, boolean),
  public.stream_get(),
  public.stream_push(uuid, uuid, boolean, jsonb),
  public.admin_players(uuid, uuid),
  public.admin_action(uuid, uuid, text, uuid, text, integer)
to anon;
