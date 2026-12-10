-- Daily check-in streak (10..60 coins over 7 days) and daily missions.
-- Mirrors Economy.dailyStreakCoins and Economy.missions in the app.

alter table public.profiles add column daily_streak integer not null default 0;

create or replace function public.claim_daily_bonus() returns integer
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); p profiles; v_streak integer; v_coins integer;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into p from profiles where id = uid for update;
  if p.last_daily_bonus = current_date then return 0; end if;
  v_streak := case when p.last_daily_bonus = current_date - 1
                   then p.daily_streak % 7 + 1 else 1 end;
  v_coins := (array[10, 15, 20, 25, 30, 40, 60])[v_streak];
  update profiles set last_daily_bonus = current_date, daily_streak = v_streak where id = uid;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, v_coins, 'daily', 'streak:' || current_date || ':' || v_streak);
  return v_coins;
end $$;

create function public.daily_status() returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'streak', case when last_daily_bonus = current_date then daily_streak
                   when last_daily_bonus = current_date - 1 then daily_streak % 7
                   else 0 end,
    'claimed_today', coalesce(last_daily_bonus = current_date, false))
  from profiles where id = auth.uid();
$$;

create function public._missions() returns table (id text, goal integer, coins integer)
language sql immutable as $$
  values ('play_3', 3, 15), ('ads_2', 2, 10), ('earn_100', 100, 20);
$$;

create function public._mission_progress(p_user uuid, p_id text) returns integer
language sql stable security definer set search_path = public as $$
  select case p_id
    when 'play_3' then (select count(*)::integer from game_sessions
                        where user_id = p_user and finished_at >= current_date)
    when 'ads_2' then (select count(*)::integer from coin_ledger
                       where user_id = p_user and source = 'ad' and created_at >= current_date)
    when 'earn_100' then (select coalesce(sum(amount), 0)::integer from coin_ledger
                          where user_id = p_user and amount > 0
                            and source not in ('daily', 'adjustment')
                            and created_at >= current_date)
    else 0 end;
$$;

create function public.daily_missions() returns json
language sql stable security definer set search_path = public as $$
  select coalesce(json_agg(json_build_object(
    'id', m.id, 'goal', m.goal, 'coins', m.coins,
    'progress', _mission_progress(auth.uid(), m.id),
    'claimed', exists (select 1 from coin_ledger l
                       where l.user_id = auth.uid() and l.source = 'daily'
                         and l.ref = 'mission:' || m.id || ':' || current_date))), '[]'::json)
  from _missions() m where auth.uid() is not null;
$$;

create function public.claim_mission(p_id text) returns integer
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); m record; v_ref text;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into m from _missions() x where x.id = p_id;
  if not found then raise exception 'unknown_mission'; end if;
  v_ref := 'mission:' || p_id || ':' || current_date;
  if exists (select 1 from coin_ledger where user_id = uid and source = 'daily' and ref = v_ref) then
    return 0;
  end if;
  if _mission_progress(uid, p_id) < m.goal then return 0; end if;
  insert into coin_ledger (user_id, amount, source, ref) values (uid, m.coins, 'daily', v_ref);
  return m.coins;
end $$;

revoke all on function public._mission_progress(uuid, text) from public, anon, authenticated;
revoke execute on function public.daily_status(), public.daily_missions(),
  public.claim_mission(text) from public, anon;
grant execute on function public.daily_status(), public.daily_missions(),
  public.claim_mission(text) to authenticated;
