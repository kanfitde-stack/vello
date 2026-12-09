-- Referrals, profile summary, and the Memory Cards game.

alter table public.profiles add column referral_rewarded boolean not null default false;

-- ---------------------------------------------------------------- games
-- Per-game minimum round length (anti-bot) replaces the fixed 25 seconds.
create or replace function public.start_game(p_game text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory') then raise exception 'unknown_game'; end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

create or replace function public.finish_game(p_session_id uuid, p_score integer) returns integer
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := _require_user();
  s game_sessions;
  secs numeric;
  min_secs integer;
  v_coins integer;
  today integer;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));

  select * into s from game_sessions
    where id = p_session_id and user_id = uid and finished_at is null
    for update;
  if not found then raise exception 'invalid_session'; end if;

  min_secs := case s.game when 'memory' then 15 else 25 end;
  secs := extract(epoch from now() - s.started_at);
  if secs < min_secs or secs > 600 or p_score < 0 or p_score > secs * 3 then
    update game_sessions set finished_at = now(), score = p_score, coins = 0 where id = s.id;
    return 0;
  end if;

  v_coins := least(p_score / 5, 20);
  select coalesce(sum(amount), 0) into today from coin_ledger
    where user_id = uid and source = 'game' and created_at >= date_trunc('day', now());
  v_coins := greatest(0, least(v_coins, 300 - today));

  update game_sessions set finished_at = now(), score = p_score, coins = v_coins where id = s.id;
  if v_coins > 0 then
    insert into coin_ledger (user_id, amount, source, ref) values (uid, v_coins, 'game', s.id::text);
  end if;
  return v_coins;
end $$;

-- ---------------------------------------------------------------- referrals
-- A new user enters a friend's code once. When the new user has earned
-- 1,000 coins (from anything except referrals/adjustments), both get 200.
create function public.apply_referral_code(p_code text) returns void
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); ref_id uuid;
begin
  select id into ref_id from profiles where referral_code = upper(trim(p_code));
  if ref_id is null or ref_id = uid then raise exception 'bad_referral'; end if;
  update profiles set referred_by = ref_id where id = uid and referred_by is null;
  if not found then raise exception 'already_referred'; end if;
end $$;

create function public._referral_check() returns trigger
language plpgsql security definer set search_path = public as $$
declare p profiles; earned integer;
begin
  if new.amount <= 0 or new.source in ('referral', 'adjustment', 'withdrawal') then
    return new;
  end if;
  select * into p from profiles where id = new.user_id for update;
  if p.referred_by is null or p.referral_rewarded then return new; end if;

  select coalesce(sum(amount), 0) into earned from coin_ledger
    where user_id = new.user_id and amount > 0
      and source not in ('referral', 'adjustment');
  if earned < 1000 then return new; end if;

  update profiles set referral_rewarded = true where id = p.id;
  insert into coin_ledger (user_id, amount, source, ref)
    values (p.id, 200, 'referral', 'joined:' || p.referred_by),
           (p.referred_by, 200, 'referral', 'invited:' || p.id);
  return new;
end $$;

create trigger referral_reward after insert on public.coin_ledger
  for each row execute function public._referral_check();

-- ---------------------------------------------------------------- profile summary
create function public.my_profile() returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'referral_code', p.referral_code,
    'display_name', p.display_name,
    'referred_by_code', (select r.referral_code from profiles r where r.id = p.referred_by),
    'total_earned', (select coalesce(sum(amount), 0) from coin_ledger
                     where user_id = p.id and amount > 0 and source <> 'adjustment'),
    'games_played', (select count(*) from game_sessions
                     where user_id = p.id and finished_at is not null))
  from profiles p where p.id = auth.uid();
$$;

-- Codes are upper-case so they are easy to type.
alter table public.profiles alter column referral_code
  set default upper(substr(md5(gen_random_uuid()::text), 1, 8));
update public.profiles set referral_code = upper(referral_code);

revoke all on function public._referral_check() from public, anon, authenticated;
revoke execute on function public.apply_referral_code(text), public.my_profile() from public, anon;
grant execute on function public.apply_referral_code(text), public.my_profile() to authenticated;
