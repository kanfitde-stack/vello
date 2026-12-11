-- Recently paid cash outs, shown in the rewards store so players can see
-- that Vello pays. Only a masked name, the avatar, amount and reward type:
-- never the email or account details.
create or replace function public.recent_payouts()
returns table (name text, avatar text, usd_cents integer, method text,
               reward_brand text, paid_at timestamptz)
language plpgsql
security definer
set search_path = public
as $$
begin
  perform _require_user();
  return query
    select left(coalesce(nullif(p.display_name, ''), 'player'), 1) || '***',
           p.avatar, w.usd_cents, w.method, w.reward_brand, w.updated_at
    from withdrawals w
    join profiles p on p.id = w.user_id
    where w.status = 'paid'
      and not coalesce(p.is_banned, false)
      and w.updated_at > now() - interval '30 days'
    order by w.updated_at desc
    limit 10;
end $$;

revoke all on function public.recent_payouts() from public, anon;
grant execute on function public.recent_payouts() to authenticated;
