-- Coins earned per day (UTC) over the last 35 days, for the profile's
-- activity calendar. Cash outs and adjustments excluded; days with nothing
-- are left out. Returns {"2026-12-11": 120, ...}.
create or replace function public.my_daily_coins()
returns json
language plpgsql
stable
security definer
set search_path = public
as $$
declare uid uuid := _require_user();
begin
  return coalesce((
    select json_object_agg(d, coins)
    from (
      select (created_at at time zone 'utc')::date::text as d,
             sum(amount)::integer as coins
      from coin_ledger
      where user_id = uid and amount > 0
        and source not in ('withdrawal', 'adjustment')
        and created_at >= ((now() at time zone 'utc')::date - 34)::timestamp at time zone 'utc'
      group by 1
    ) t
  ), '{}'::json);
end $$;

revoke all on function public.my_daily_coins() from public, anon;
grant execute on function public.my_daily_coins() to authenticated;
