-- Rewards store: which brand the user picked (PayPal, Amazon, Google Play...).

alter table public.withdrawals add column reward_brand text
  check (reward_brand in ('paypal', 'amazon', 'google_play', 'apple', 'steam', 'visa'));

-- Retire the 3-argument version without dropping it (nobody can call it).
alter function public.request_withdrawal(integer, text, text) rename to _request_withdrawal_v1;
revoke all on function public._request_withdrawal_v1(integer, text, text) from public, anon, authenticated;

create function public.request_withdrawal(
  p_coins integer, p_method text, p_destination text, p_brand text default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); wid uuid;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  if p_coins < 1000 then raise exception 'below_minimum'; end if;
  if p_method not in ('paypal', 'gift_card') then raise exception 'bad_method'; end if;
  if (p_method = 'paypal') <> (coalesce(p_brand, 'paypal') = 'paypal') then
    raise exception 'bad_method';
  end if;
  if p_destination !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'bad_destination'; end if;
  if _balance(uid) < p_coins then raise exception 'insufficient_balance'; end if;

  insert into withdrawals (user_id, coins, usd_cents, method, destination, reward_brand)
    values (uid, p_coins, p_coins / 10, p_method, trim(p_destination), p_brand)
    returning id into wid;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, -p_coins, 'withdrawal', wid::text);
  return wid;
end $$;

revoke execute on function public.request_withdrawal(integer, text, text, text) from public, anon;
grant execute on function public.request_withdrawal(integer, text, text, text) to authenticated;
