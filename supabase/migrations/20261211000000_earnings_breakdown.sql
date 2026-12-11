-- Where a player's coins came from in the last 30 days, by source.
-- Only earnings: cash outs, refunds and owner adjustments are left out.
create or replace function public.my_earnings_breakdown()
returns table (source text, coins bigint)
language plpgsql
security definer
set search_path = public
as $$
declare uid uuid := _require_user();
begin
  return query
    select l.source::text, sum(l.amount)::bigint
    from coin_ledger l
    where l.user_id = uid
      and l.amount > 0
      and l.source not in ('withdrawal', 'adjustment')
      and l.created_at > now() - interval '30 days'
    group by l.source
    order by 2 desc;
end $$;

revoke all on function public.my_earnings_breakdown() from public, anon;
grant execute on function public.my_earnings_breakdown() to authenticated;
