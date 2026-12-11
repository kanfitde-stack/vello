-- New achievement "all_games": score in each of the 9 games once (+75).
-- Must match Economy.achievements in the app.
create or replace function public._achievements()
returns table (id text, goal integer, coins integer)
language sql
immutable
set search_path = public
as $$
  values ('first_game', 1, 10), ('games_50', 50, 100), ('streak_7', 1, 50),
         ('earn_1k', 1000, 25), ('earn_10k', 10000, 150), ('first_cashout', 1, 100),
         ('invite_1', 1, 50), ('invite_5', 5, 300), ('spin_7', 7, 30),
         ('ads_25', 25, 30), ('offer_1', 1, 50),
         ('games_100', 100, 150), ('weekly_1', 1, 50), ('gotd_7', 7, 40),
         ('all_games', 9, 75);
$$;

create or replace function public._achievement_progress(p_user uuid, p_id text)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select case p_id
    when 'first_game' then (select count(*)::integer from game_sessions
                            where user_id = p_user and finished_at is not null)
    when 'games_50' then (select count(*)::integer from game_sessions
                          where user_id = p_user and finished_at is not null)
    when 'games_100' then (select count(*)::integer from game_sessions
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
    when 'weekly_1' then (select count(*)::integer from coin_ledger
                          where user_id = p_user and ref like 'weekly:%')
    when 'gotd_7' then (select count(*)::integer from coin_ledger
                        where user_id = p_user and ref like 'gotd:%')
    when 'all_games' then (select count(distinct game)::integer from game_sessions
                           where user_id = p_user and finished_at is not null
                             and score > 0)
    else 0 end;
$$;
