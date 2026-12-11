-- Owner 7-day chart, per-game stats for players, and the game of the day
-- (first valid round of that game each day pays +10 coins).

create or replace function public._game_of_day(p_day date default current_date)
returns text
language sql
immutable
set search_path = public
as $$
  select (array['tap_rush', 'memory', 'color_match', 'coin_catch', 'stack',
                'quick_math', 'reaction', 'pattern'])
         [((p_day - date '2026-01-01') % 8 + 8) % 8 + 1];
$$;

create or replace function public.admin_daily(p_days integer default 7)
returns json
language plpgsql
stable
security definer
set search_path = public
as $$
declare n integer := least(greatest(coalesce(p_days, 7), 1), 31);
begin
  perform _require_admin();
  return (
    select coalesce(json_agg(row_to_json(t) order by t.day), '[]'::json) from (
      select d::date as day,
        (select coalesce(sum(amount), 0) from coin_ledger
          where created_at >= d and created_at < d + interval '1 day'
            and amount > 0 and source not in ('withdrawal', 'adjustment')) as coins_in,
        (select coalesce(sum(usd_cents), 0) from withdrawals
          where created_at >= d and created_at < d + interval '1 day') as requested_cents,
        (select count(*) from profiles
          where created_at >= d and created_at < d + interval '1 day') as new_users
      from generate_series(current_date - (n - 1), current_date, interval '1 day') d
    ) t);
end $$;
revoke all on function public.admin_daily(integer) from public, anon;
grant execute on function public.admin_daily(integer) to authenticated;

create or replace function public.my_game_stats()
returns json
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(json_agg(row_to_json(t) order by t.rounds desc), '[]'::json) from (
    select game, count(*) as rounds, coalesce(max(score), 0) as best,
           coalesce(sum(coins), 0) as coins
    from game_sessions
    where user_id = auth.uid() and finished_at is not null
    group by game) t;
$$;
revoke all on function public.my_game_stats() from public, anon;
grant execute on function public.my_game_stats() to authenticated;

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
  v_bonus integer := 0;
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
  -- Game of the day: +10 once a day for a real round (score > 0).
  if p_score > 0 and s.game = _game_of_day() and not exists (
    select 1 from coin_ledger where user_id = uid and ref = 'gotd:' || current_date
  ) then
    v_bonus := 10;
    insert into coin_ledger (user_id, amount, source, ref)
      values (uid, v_bonus, 'daily', 'gotd:' || current_date);
  end if;
  return v_coins + v_bonus;
end $$;
