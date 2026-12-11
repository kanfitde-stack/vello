-- Owner: the 10 players who earned the most coins today (UTC), to spot
-- abuse early. Owner adjustments and cash outs don't count.
create or replace function public.admin_top_earners()
returns json
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  perform _require_admin();
  return (select coalesce(json_agg(row_to_json(t)), '[]'::json) from (
    select p.id as user_id,
           coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
           u.email, p.is_banned,
           (current_date - p.created_at::date) as account_days,
           _balance(p.id) as balance,
           e.today_coins,
           (select count(*) from game_sessions g
             where g.user_id = p.id and g.finished_at >= date_trunc('day', now())) as games
    from (select l.user_id, sum(l.amount)::integer as today_coins
          from coin_ledger l
          where l.amount > 0
            and l.source not in ('adjustment', 'withdrawal')
            and l.created_at >= date_trunc('day', now())
          group by l.user_id
          order by 2 desc
          limit 10) e
    join profiles p on p.id = e.user_id
    join auth.users u on u.id = p.id
    order by e.today_coins desc) t);
end $$;

revoke all on function public.admin_top_earners() from public, anon;
grant execute on function public.admin_top_earners() to authenticated;
