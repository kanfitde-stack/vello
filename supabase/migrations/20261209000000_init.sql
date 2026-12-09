-- Vello core schema: coins ledger, games, withdrawals.
-- Rules mirrored in lib/src/data/economy.dart. The server is the source of truth.
--
-- Security model:
--   * Clients can only SELECT their own rows (RLS). No direct INSERT/UPDATE.
--   * All writes go through SECURITY DEFINER functions below.
--   * Survey/offer coins arrive only via the offerwall-postback edge function
--     (service role), never from the app.

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  country text,
  referral_code text unique default substr(md5(gen_random_uuid()::text), 1, 8),
  referred_by uuid references public.profiles (id),
  is_banned boolean not null default false,
  last_daily_bonus date,
  created_at timestamptz not null default now()
);

create table public.coin_ledger (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  amount integer not null check (amount <> 0),
  source text not null check (source in
    ('game', 'survey', 'offer', 'daily', 'referral', 'withdrawal', 'adjustment')),
  ref text,
  created_at timestamptz not null default now()
);
create index coin_ledger_user_idx on public.coin_ledger (user_id, created_at desc);
-- A provider transaction can only be credited once (postbacks may be retried).
create unique index coin_ledger_provider_ref_idx on public.coin_ledger (source, ref)
  where source in ('survey', 'offer');

create table public.game_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  game text not null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  score integer,
  coins integer
);
create index game_sessions_user_idx on public.game_sessions (user_id, started_at desc);

create table public.withdrawals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  coins integer not null check (coins > 0),
  usd_cents integer not null,
  method text not null check (method in ('paypal', 'gift_card')),
  destination text not null,
  status text not null default 'pending'
    check (status in ('pending', 'reviewing', 'approved', 'paid', 'rejected')),
  reject_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index withdrawals_user_idx on public.withdrawals (user_id, created_at desc);

create view public.balances with (security_invoker = true) as
  select p.id as user_id, coalesce(sum(l.amount), 0)::integer as coins
  from public.profiles p
  left join public.coin_ledger l on l.user_id = p.id
  group by p.id;

-- ---------------------------------------------------------------- RLS
alter table public.profiles enable row level security;
alter table public.coin_ledger enable row level security;
alter table public.game_sessions enable row level security;
alter table public.withdrawals enable row level security;

create policy "own profile" on public.profiles for select using (id = auth.uid());
create policy "own ledger" on public.coin_ledger for select using (user_id = auth.uid());
create policy "own games" on public.game_sessions for select using (user_id = auth.uid());
create policy "own withdrawals" on public.withdrawals for select using (user_id = auth.uid());

-- New auth user -> profile row.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------- helpers
create function public._require_user() returns uuid
language plpgsql stable security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  if exists (select 1 from profiles where id = uid and is_banned) then
    raise exception 'account_banned';
  end if;
  return uid;
end $$;

create function public._balance(p_user uuid) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(sum(amount), 0)::integer from coin_ledger where user_id = p_user;
$$;

-- ---------------------------------------------------------------- games
-- Constants: 1 coin per 5 points, max 20 coins per round, 300 per day,
-- a round must last at least 25 seconds, max 3 points per second.
create function public.start_game(p_game text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush') then raise exception 'unknown_game'; end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

create function public.finish_game(p_session_id uuid, p_score integer) returns integer
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := _require_user();
  s game_sessions;
  secs numeric;
  v_coins integer;
  today integer;
begin
  -- Serialise this user's coin changes.
  perform pg_advisory_xact_lock(hashtext(uid::text));

  select * into s from game_sessions
    where id = p_session_id and user_id = uid and finished_at is null
    for update;
  if not found then raise exception 'invalid_session'; end if;

  secs := extract(epoch from now() - s.started_at);
  if secs < 25 or secs > 600 or p_score < 0 or p_score > secs * 3 then
    update game_sessions set finished_at = now(), score = p_score, coins = 0
      where id = s.id;
    return 0;
  end if;

  v_coins := least(p_score / 5, 20);
  select coalesce(sum(amount), 0) into today from coin_ledger
    where user_id = uid and source = 'game' and created_at >= date_trunc('day', now());
  v_coins := greatest(0, least(v_coins, 300 - today));

  update game_sessions set finished_at = now(), score = p_score, coins = v_coins
    where id = s.id;
  if v_coins > 0 then
    insert into coin_ledger (user_id, amount, source, ref) values (uid, v_coins, 'game', s.id::text);
  end if;
  return v_coins;
end $$;

-- ---------------------------------------------------------------- daily bonus
create function public.claim_daily_bonus() returns integer
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user();
begin
  update profiles set last_daily_bonus = current_date
    where id = uid and (last_daily_bonus is null or last_daily_bonus < current_date);
  if not found then return 0; end if;
  insert into coin_ledger (user_id, amount, source) values (uid, 10, 'daily');
  return 10;
end $$;

-- ---------------------------------------------------------------- withdrawals
-- 1,000 coins = 1 USD, minimum 1,000 coins. Coins are taken immediately;
-- a rejected withdrawal is refunded by reject_withdrawal().
create function public.request_withdrawal(p_coins integer, p_method text, p_destination text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); wid uuid;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  if p_coins < 1000 then raise exception 'below_minimum'; end if;
  if p_method not in ('paypal', 'gift_card') then raise exception 'bad_method'; end if;
  if p_destination !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'bad_destination'; end if;
  if _balance(uid) < p_coins then raise exception 'insufficient_balance'; end if;

  insert into withdrawals (user_id, coins, usd_cents, method, destination)
    values (uid, p_coins, p_coins / 10, p_method, trim(p_destination))
    returning id into wid;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, -p_coins, 'withdrawal', wid::text);
  return wid;
end $$;

-- Admin only (service role / dashboard): reject and refund.
create function public.reject_withdrawal(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare w withdrawals;
begin
  update withdrawals set status = 'rejected', reject_reason = p_reason, updated_at = now()
    where id = p_id and status in ('pending', 'reviewing')
    returning * into w;
  if not found then raise exception 'not_rejectable'; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (w.user_id, w.coins, 'adjustment', 'refund:' || w.id);
end $$;

-- Service role only: credit a survey/offer once per provider transaction.
create function public.credit_provider_reward(
  p_user uuid, p_source text, p_ref text, p_coins integer) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if p_source not in ('survey', 'offer') or p_coins = 0 then raise exception 'bad_reward'; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (p_user, p_coins, p_source, p_ref)
    on conflict (source, ref) where source in ('survey', 'offer') do nothing;
  return found;
end $$;

-- ---------------------------------------------------------------- grants
revoke all on function public.reject_withdrawal(uuid, text) from public, anon, authenticated;
revoke all on function public.credit_provider_reward(uuid, text, text, integer) from public, anon, authenticated;
revoke all on function public._require_user() from public, anon, authenticated;
revoke all on function public._balance(uuid) from public, anon, authenticated;
revoke execute on function public.start_game(text), public.finish_game(uuid, integer),
  public.claim_daily_bonus(), public.request_withdrawal(integer, text, text) from public, anon;
grant execute on function public.start_game(text), public.finish_game(uuid, integer),
  public.claim_daily_bonus(), public.request_withdrawal(integer, text, text) to authenticated;
grant select on public.balances to authenticated;
-- Supabase grants table rights to anon/authenticated by default; RLS already
-- blocks writes (no write policies), but we also remove the rights outright.
revoke all on public.profiles, public.coin_ledger, public.game_sessions, public.withdrawals
  from anon, authenticated;
grant select on public.profiles, public.coin_ledger, public.game_sessions, public.withdrawals
  to authenticated;
