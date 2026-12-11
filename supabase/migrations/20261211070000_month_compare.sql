-- Coins earned this calendar month (UTC) and the whole month before, for the
-- wallet's month line. Cash outs and adjustments excluded.
create or replace function public.my_month_compare()
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  mo timestamptz := date_trunc('month', now());
begin
  return json_build_object(
    'this_month', (select coalesce(sum(amount), 0) from coin_ledger
                   where user_id = uid and amount > 0
                     and source not in ('withdrawal', 'adjustment')
                     and created_at >= mo),
    'last_month', (select coalesce(sum(amount), 0) from coin_ledger
                   where user_id = uid and amount > 0
                     and source not in ('withdrawal', 'adjustment')
                     and created_at >= mo - interval '1 month'
                     and created_at < mo));
end $$;

revoke all on function public.my_month_compare() from public, anon;
grant execute on function public.my_month_compare() to authenticated;
