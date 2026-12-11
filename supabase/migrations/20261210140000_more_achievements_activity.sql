-- Three more achievements and the owner's activity log.

create or replace function public._achievements()
returns table(id text, goal integer, coins integer)
language sql
immutable
set search_path = public
as $$
  values ('first_game', 1, 10), ('games_50', 50, 100), ('streak_7', 1, 50),
         ('earn_1k', 1000, 25), ('earn_10k', 10000, 150), ('first_cashout', 1, 100),
         ('invite_1', 1, 50), ('invite_5', 5, 300), ('spin_7', 7, 30),
         ('ads_25', 25, 30), ('offer_1', 1, 50),
         ('games_100', 100, 150), ('weekly_1', 1, 50), ('gotd_7', 7, 40);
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
    else 0 end;
$$;

create or replace function public.admin_activity()
returns json
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform _require_admin();
  return (
    select coalesce(json_agg(row_to_json(t) order by t.created_at desc), '[]'::json) from (
      select l.id, l.action, l.target, l.detail, l.created_at,
             coalesce(p.display_name, 'owner') as admin
      from admin_log l left join profiles p on p.id = l.admin_id
      order by l.created_at desc
      limit 100) t);
end $$;
revoke all on function public.admin_activity() from public, anon;
grant execute on function public.admin_activity() to authenticated;
