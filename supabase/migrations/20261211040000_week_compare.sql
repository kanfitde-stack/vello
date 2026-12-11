-- Coins earned this week (from Monday 00:00 UTC) and the whole week before,
-- for the wallet's "vs last week" line. Cash outs and adjustments excluded.
create or replace function public.my_week_compare()
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  wk timestamptz := date_trunc('week', now());
begin
  return json_build_object(
    'this_week', (select coalesce(sum(amount), 0) from coin_ledger
                  where user_id = uid and amount > 0
                    and source not in ('withdrawal', 'adjustment')
                    and created_at >= wk),
    'last_week', (select coalesce(sum(amount), 0) from coin_ledger
                  where user_id = uid and amount > 0
                    and source not in ('withdrawal', 'adjustment')
                    and created_at >= wk - interval '7 days'
                    and created_at < wk));
end $$;

revoke all on function public.my_week_compare() from public, anon;
grant execute on function public.my_week_compare() to authenticated;
