-- Double-coins boost the owner can switch on for 1-24 hours, and the
-- Pattern game.

create or replace function public._boost_active()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select value from app_config where key = 'boost_until') ~ '^\d{4}-'
      and (select value from app_config where key = 'boost_until')::timestamptz > now(),
    false);
$$;
revoke all on function public._boost_active() from public, anon, authenticated;

create or replace function public.admin_start_boost(p_hours integer)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  aid uuid := _require_admin();
  v_until timestamptz;
begin
  if p_hours is null or p_hours < 1 or p_hours > 24 then
    raise exception 'bad_config';
  end if;
  v_until := now() + make_interval(hours => p_hours);
  insert into app_config values ('boost_until', v_until::text)
    on conflict (key) do update set value = excluded.value;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'boost', 'start', jsonb_build_object('hours', p_hours));
  return v_until::text;
end $$;

create or replace function public.admin_stop_boost()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare aid uuid := _require_admin();
begin
  update app_config set value = '' where key = 'boost_until';
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'boost', 'stop', '{}'::jsonb);
end $$;

revoke all on function public.admin_start_boost(integer) from public, anon;
revoke all on function public.admin_stop_boost() from public, anon;
grant execute on function public.admin_start_boost(integer) to authenticated;
grant execute on function public.admin_stop_boost() to authenticated;

create or replace function public.start_game(p_game text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory', 'color_match', 'coin_catch', 'stack',
                    'quick_math', 'reaction', 'pattern') then
    raise exception 'unknown_game';
  end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

-- Same rules as before; during a boost each round pays double (cap 40).
-- The 300 coins a day cap from games stays.
create or replace function public.finish_game(p_session_id uuid, p_score integer)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  s game_sessions;
  secs numeric;
  min_secs integer;
  v_coins integer;
  today integer;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into s from game_sessions
    where id = p_session_id and user_id = uid and finished_at is null
    for update;
  if not found then raise exception 'invalid_session'; end if;
  min_secs := case s.game when 'memory' then 15 else 25 end;
  secs := extract(epoch from now() - s.started_at);
  if secs < min_secs or secs > 600 or p_score < 0 or p_score > secs * 3 then
    update game_sessions set finished_at = now(), score = p_score, coins = 0 where id = s.id;
    return 0;
  end if;
  v_coins := least(p_score / 5, 20);
  if _boost_active() then v_coins := v_coins * 2; end if;
  select coalesce(sum(amount), 0) into today from coin_ledger
    where user_id = uid and source = 'game' and created_at >= date_trunc('day', now());
  v_coins := greatest(0, least(v_coins, 300 - today));
  update game_sessions set finished_at = now(), score = p_score, coins = v_coins where id = s.id;
  if v_coins > 0 then
    insert into coin_ledger (user_id, amount, source, ref) values (uid, v_coins, 'game', s.id::text);
  end if;
  return v_coins;
end $$;
