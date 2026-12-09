-- Rewarded ads, the Color Match game, and sign-in required for cash out.

-- ---------------------------------------------------------------- ledger source
alter table public.coin_ledger drop constraint coin_ledger_source_check;
alter table public.coin_ledger add constraint coin_ledger_source_check check (source in
  ('game', 'survey', 'offer', 'ad', 'daily', 'referral', 'withdrawal', 'adjustment'));

drop index public.coin_ledger_provider_ref_idx;
create unique index coin_ledger_provider_ref_idx on public.coin_ledger (source, ref)
  where source in ('survey', 'offer', 'ad');

-- ---------------------------------------------------------------- games
create or replace function public.start_game(p_game text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory', 'color_match') then raise exception 'unknown_game'; end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

-- ---------------------------------------------------------------- rewarded ads
-- 5 coins per ad, at most 10 ads per user per day. Called only by the
-- admob-ssv edge function (service role) after it verified Google's signature.
create function public.credit_ad_reward(p_user uuid, p_transaction text) returns boolean
language plpgsql security definer set search_path = public as $$
declare today integer;
begin
  perform pg_advisory_xact_lock(hashtext(p_user::text));
  select count(*) into today from coin_ledger
    where user_id = p_user and source = 'ad' and created_at >= date_trunc('day', now());
  if today >= 10 then return false; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (p_user, 5, 'ad', 'admob:' || p_transaction)
    on conflict (source, ref) where source in ('survey', 'offer', 'ad') do nothing;
  return found;
end $$;

create function public.ads_left_today() returns integer
language sql stable security definer set search_path = public as $$
  select greatest(0, 10 - count(*))::integer from coin_ledger
  where user_id = auth.uid() and source = 'ad' and created_at >= date_trunc('day', now());
$$;

-- credit_provider_reward must accept the widened unique index.
create or replace function public.credit_provider_reward(
  p_user uuid, p_source text, p_ref text, p_coins integer) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if p_source not in ('survey', 'offer') or p_coins = 0 then raise exception 'bad_reward'; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (p_user, p_coins, p_source, p_ref)
    on conflict (source, ref) where source in ('survey', 'offer', 'ad') do nothing;
  return found;
end $$;

-- ---------------------------------------------------------------- cash out needs a real account
create or replace function public.request_withdrawal(
  p_coins integer, p_method text, p_destination text, p_brand text default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); wid uuid;
begin
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'login_required';
  end if;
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

revoke all on function public.credit_ad_reward(uuid, text) from public, anon, authenticated;
revoke all on function public.credit_provider_reward(uuid, text, text, integer) from public, anon, authenticated;
revoke execute on function public.ads_left_today() from public, anon;
grant execute on function public.ads_left_today() to authenticated;
