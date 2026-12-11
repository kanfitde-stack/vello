-- Achievements, personal bests, and two new games (Quick Math, Reaction).
-- Mirrors Economy.achievements in the app.

create function public._achievements() returns table (id text, goal integer, coins integer)
language sql immutable set search_path = public as $$
  values ('first_game', 1, 10), ('games_50', 50, 100), ('streak_7', 1, 50),
         ('earn_1k', 1000, 25), ('earn_10k', 10000, 150), ('first_cashout', 1, 100),
         ('invite_1', 1, 50), ('invite_5', 5, 300), ('spin_7', 7, 30),
         ('ads_25', 25, 30), ('offer_1', 1, 50);
$$;

create function public._achievement_progress(p_user uuid, p_id text) returns integer
language sql stable security definer set search_path = public as $$
  select case p_id
    when 'first_game' then (select count(*)::integer from game_sessions
                            where user_id = p_user and finished_at is not null)
    when 'games_50' then (select count(*)::integer from game_sessions
                          where user_id = p_user and finished_at is not null)
    when 'streak_7' then (select count(*)::integer from coin_ledger
                          where user_id = p_user and source = 'daily' and ref like 'streak:%:7')
    when 'earn_1k' then (select coalesce(sum(amount), 0)::integer from coin_ledger
                         where user_id = p_user and amount > 0
                           and source not in ('adjustment', 'withdrawal')
                           and coalesce(ref, '') not like 'ach:%')
    when 'earn_10k' then (select coalesce(sum(amount), 0)::integer from coin_ledger
                          where user_id = p_user and amount > 0
                            and source not in ('adjustment', 'withdrawal')
                            and coalesce(ref, '') not like 'ach:%')
    when 'first_cashout' then (select count(*)::integer from withdrawals
                               where user_id = p_user and status <> 'rejected')
    when 'invite_1' then (select count(*)::integer from profiles
                          where referred_by = p_user and referral_rewarded)
    when 'invite_5' then (select count(*)::integer from profiles
                          where referred_by = p_user and referral_rewarded)
    when 'spin_7' then (select count(*)::integer from coin_ledger
                        where user_id = p_user and source = 'daily' and ref like 'spin:%')
    when 'ads_25' then (select count(*)::integer from coin_ledger
                        where user_id = p_user and source = 'ad')
    when 'offer_1' then (select count(*)::integer from coin_ledger
                         where user_id = p_user and source = 'offer')
    else 0 end;
$$;

create function public.achievements() returns json
language sql stable security definer set search_path = public as $$
  select coalesce(json_agg(json_build_object(
    'id', a.id, 'goal', a.goal, 'coins', a.coins,
    'progress', _achievement_progress(auth.uid(), a.id),
    'claimed', exists (select 1 from coin_ledger l
                       where l.user_id = auth.uid() and l.source = 'daily'
                         and l.ref = 'ach:' || a.id))), '[]'::json)
  from _achievements() a where auth.uid() is not null;
$$;

create function public.claim_achievement(p_id text) returns integer
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); a record;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into a from _achievements() x where x.id = p_id;
  if not found then raise exception 'unknown_achievement'; end if;
  if exists (select 1 from coin_ledger
             where user_id = uid and source = 'daily' and ref = 'ach:' || p_id) then
    return 0;
  end if;
  if _achievement_progress(uid, p_id) < a.goal then return 0; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, a.coins, 'daily', 'ach:' || p_id);
  return a.coins;
end $$;

-- Highest score per game from rounds that ran their course (15 s or more).
create function public.my_best_scores() returns json
language sql stable security definer set search_path = public as $$
  select coalesce(json_object_agg(game, best), '{}'::json) from (
    select game, max(score) as best from game_sessions
    where user_id = auth.uid() and finished_at is not null and score is not null
      and finished_at - started_at >= interval '15 seconds'
    group by game) t;
$$;

create or replace function public.start_game(p_game text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory', 'color_match', 'coin_catch', 'stack',
                    'quick_math', 'reaction') then
    raise exception 'unknown_game';
  end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

revoke all on function public._achievements(), public._achievement_progress(uuid, text)
  from public, anon, authenticated;
revoke execute on function public.achievements(), public.claim_achievement(text),
  public.my_best_scores() from public, anon;
grant execute on function public.achievements(), public.claim_achievement(text),
  public.my_best_scores() to authenticated;
