-- Batch 2: server notifications, owner broadcasts, promo codes, owner player
-- tools, second spin after an ad, app version config, profile name/avatar,
-- invited friends list.

-- ---------------------------------------------------------------- notifications
-- user_id null = a broadcast to everyone. Personal ones carry a kind the app
-- translates (cashout_paid, cashout_rejected, referral) plus data.
create table public.notifications (
  id bigint generated always as identity primary key,
  user_id uuid references public.profiles (id) on delete cascade,
  kind text not null,
  title text,
  body text,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;
revoke all on public.notifications from anon, authenticated;

alter table public.profiles add column notifs_seen_at timestamptz not null default now();
alter table public.profiles add column avatar text;

create function public.my_notifications() returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'unread', (select count(*) from notifications n, profiles p
               where p.id = auth.uid()
                 and (n.user_id = p.id or (n.user_id is null and n.created_at >= p.created_at))
                 and n.created_at > p.notifs_seen_at),
    'items', (select coalesce(json_agg(row_to_json(t) order by t.created_at desc), '[]'::json) from (
      select n.id, n.kind, n.title, n.body, n.data, n.created_at,
             n.created_at > p.notifs_seen_at as unread
      from notifications n, profiles p
      where p.id = auth.uid()
        and (n.user_id = p.id or (n.user_id is null and n.created_at >= p.created_at))
      order by n.created_at desc limit 50) t))
  where auth.uid() is not null;
$$;

create function public.mark_notifications_read() returns void
language sql security definer set search_path = public as $$
  update profiles set notifs_seen_at = now() where id = auth.uid();
$$;

-- Cash out paid or rejected -> tell the player.
create function public._notify_withdrawal() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status in ('paid', 'rejected') then
    insert into notifications (user_id, kind, data) values (
      new.user_id, 'cashout_' || new.status,
      jsonb_build_object('usd_cents', new.usd_cents, 'brand', new.reward_brand,
                         'reason', new.reject_reason));
  end if;
  return new;
end $$;
create trigger withdrawal_notify after update on public.withdrawals
  for each row execute function public._notify_withdrawal();

-- Friend bonus credited -> tell the player.
create function public._notify_referral() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.source = 'referral' then
    insert into notifications (user_id, kind, data)
      values (new.user_id, 'referral', jsonb_build_object('coins', new.amount));
  end if;
  return new;
end $$;
create trigger referral_notify after insert on public.coin_ledger
  for each row execute function public._notify_referral();

create function public.admin_broadcast(p_title text, p_body text) returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin();
begin
  if coalesce(trim(p_title), '') = '' or length(p_title) > 80 or length(coalesce(p_body, '')) > 500 then
    raise exception 'bad_message';
  end if;
  insert into notifications (user_id, kind, title, body)
    values (null, 'broadcast', trim(p_title), trim(p_body));
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'broadcast', 'all', jsonb_build_object('title', p_title));
end $$;

-- ---------------------------------------------------------------- promo codes
create table public.promo_codes (
  code text primary key check (code ~ '^[A-Z0-9]{4,16}$'),
  coins integer not null check (coins between 1 and 5000),
  max_uses integer not null check (max_uses > 0),
  uses integer not null default 0,
  expires_at timestamptz,
  created_by uuid,
  created_at timestamptz not null default now()
);
create table public.promo_redemptions (
  code text not null references public.promo_codes (code) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (code, user_id)
);
alter table public.promo_codes enable row level security;
alter table public.promo_redemptions enable row level security;
revoke all on public.promo_codes, public.promo_redemptions from anon, authenticated;

create function public.redeem_promo(p_code text) returns integer
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); c promo_codes; v_code text := upper(trim(p_code));
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into c from promo_codes where code = v_code for update;
  if not found or (c.expires_at is not null and c.expires_at < now()) then
    raise exception 'bad_promo';
  end if;
  if c.uses >= c.max_uses then raise exception 'promo_used_up'; end if;
  insert into promo_redemptions (code, user_id) values (v_code, uid)
    on conflict do nothing;
  if not found then raise exception 'promo_already_used'; end if;
  update promo_codes set uses = uses + 1 where code = v_code;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, c.coins, 'adjustment', 'promo:' || v_code);
  return c.coins;
end $$;

create function public.admin_create_promo(p_code text, p_coins integer, p_max_uses integer,
  p_days integer default null) returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin();
begin
  insert into promo_codes (code, coins, max_uses, expires_at, created_by)
    values (upper(trim(p_code)), p_coins, p_max_uses,
            case when p_days is null then null else now() + make_interval(days => p_days) end, aid);
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'promo_create', upper(trim(p_code)),
            jsonb_build_object('coins', p_coins, 'max_uses', p_max_uses, 'days', p_days));
exception when unique_violation then raise exception 'promo_exists';
          when check_violation then raise exception 'bad_promo';
end $$;

create function public.admin_promos() returns json
language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_admin();
  return (select coalesce(json_agg(row_to_json(p) order by p.created_at desc), '[]'::json)
          from (select code, coins, max_uses, uses, expires_at, created_at from promo_codes) p);
end $$;

-- ---------------------------------------------------------------- owner player tools
create function public.admin_find_players(p_query text) returns json
language plpgsql stable security definer set search_path = public as $$
declare q text := lower(trim(p_query));
begin
  perform _require_admin();
  if length(q) < 2 then return '[]'::json; end if;
  return (select coalesce(json_agg(row_to_json(t)), '[]'::json) from (
    select p.id as user_id,
           coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
           u.email, p.is_banned, p.referral_code,
           (current_date - p.created_at::date) as account_days,
           _balance(p.id) as balance
    from profiles p join auth.users u on u.id = p.id
    where lower(coalesce(p.display_name, '')) like '%' || q || '%'
       or lower(coalesce(u.email, '')) like '%' || q || '%'
       or lower(p.referral_code) = q
       or p.id::text like q || '%'
       or 'player_' || substr(md5(p.id::text), 1, 5) = q
    order by p.created_at desc limit 30) t);
end $$;

create function public.admin_player(p_user uuid) returns json
language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_admin();
  return (select json_build_object(
    'user_id', p.id,
    'handle', coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)),
    'email', u.email, 'is_banned', p.is_banned,
    'account_days', current_date - p.created_at::date,
    'balance', _balance(p.id),
    'ledger', (select coalesce(json_agg(row_to_json(l) order by l.created_at desc), '[]'::json) from (
                 select amount, source, ref, created_at from coin_ledger
                 where user_id = p.id order by created_at desc limit 50) l),
    'games', (select count(*) from game_sessions where user_id = p.id and finished_at is not null))
    from profiles p join auth.users u on u.id = p.id where p.id = p_user);
end $$;

-- Add or take coins with a reason the player can't see. Never below zero.
create function public.admin_adjust_coins(p_user uuid, p_amount integer, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin();
begin
  if p_amount = 0 or abs(p_amount) > 100000 or coalesce(trim(p_reason), '') = '' then
    raise exception 'bad_adjustment';
  end if;
  perform pg_advisory_xact_lock(hashtext(p_user::text));
  if _balance(p_user) + p_amount < 0 then raise exception 'insufficient_balance'; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (p_user, p_amount, 'adjustment', 'admin');
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'adjust', p_user::text, jsonb_build_object('amount', p_amount, 'reason', p_reason));
end $$;

-- ---------------------------------------------------------------- second spin
-- One extra spin a day after watching a rewarded ad (an ad credited after
-- the free spin).
create function public.extra_spin_available() returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null
    and exists (select 1 from coin_ledger where user_id = auth.uid() and source = 'daily'
                and ref = 'spin:' || current_date)
    and not exists (select 1 from coin_ledger where user_id = auth.uid() and source = 'daily'
                    and ref = 'spin2:' || current_date)
    and exists (select 1 from coin_ledger a where a.user_id = auth.uid() and a.source = 'ad'
                and a.created_at > (select created_at from coin_ledger
                                    where user_id = auth.uid() and source = 'daily'
                                      and ref = 'spin:' || current_date));
$$;

create function public.spin_wheel_extra() returns json
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); total integer; pick numeric; s record;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  if not extra_spin_available() then raise exception 'no_extra_spin'; end if;
  select sum(weight) into total from _spin_slots();
  pick := random() * total;
  for s in select * from _spin_slots() order by slot loop
    pick := pick - s.weight;
    exit when pick < 0;
  end loop;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, s.coins, 'daily', 'spin2:' || current_date);
  return json_build_object('slot', s.slot, 'coins', s.coins);
end $$;

-- ---------------------------------------------------------------- app config
create table public.app_config (
  key text primary key,
  value text not null
);
alter table public.app_config enable row level security;
revoke all on public.app_config from anon, authenticated;
insert into public.app_config (key, value) values
  ('min_version', '0.0.0'), ('latest_version', '0.4.0');

create function public.get_app_config() returns json
language sql stable security definer set search_path = public as $$
  select coalesce(json_object_agg(key, value), '{}'::json) from app_config;
$$;

create function public.admin_set_config(p_key text, p_value text) returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin();
begin
  if p_key not in ('min_version', 'latest_version') or p_value !~ '^\d+\.\d+\.\d+$' then
    raise exception 'bad_config';
  end if;
  insert into app_config values (p_key, p_value)
    on conflict (key) do update set value = excluded.value;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'config', p_key, jsonb_build_object('value', p_value));
end $$;

-- ---------------------------------------------------------------- profile
create unique index profiles_display_name_idx on public.profiles (lower(display_name));

create function public.update_profile(p_name text, p_avatar text) returns void
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); v_name text := nullif(trim(p_name), '');
begin
  if v_name is not null and v_name !~ '^[[:alnum:]._]{3,20}$' then
    raise exception 'bad_name';
  end if;
  if p_avatar is not null and p_avatar !~ '^[a-z0-9_]{1,24}$' then
    raise exception 'bad_avatar';
  end if;
  update profiles set display_name = coalesce(v_name, display_name),
                      avatar = coalesce(p_avatar, avatar)
    where id = uid;
exception when unique_violation then raise exception 'name_taken';
end $$;

create or replace function public.my_profile() returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'referral_code', p.referral_code,
    'display_name', p.display_name,
    'avatar', p.avatar,
    'referred_by_code', (select r.referral_code from profiles r where r.id = p.referred_by),
    'total_earned', (select coalesce(sum(amount), 0) from coin_ledger
                     where user_id = p.id and amount > 0 and source <> 'adjustment'),
    'games_played', (select count(*) from game_sessions
                     where user_id = p.id and finished_at is not null))
  from profiles p where p.id = auth.uid();
$$;

-- Friends who joined with my code: handle, coins toward the 1,000 goal, and
-- whether the bonus was paid. Never shows their email.
create function public.my_invites() returns json
language sql stable security definer set search_path = public as $$
  select coalesce(json_agg(row_to_json(t) order by t.joined desc), '[]'::json) from (
    select coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
           p.avatar, p.created_at as joined, p.referral_rewarded as rewarded,
           least(1000, (select coalesce(sum(amount), 0) from coin_ledger
                        where user_id = p.id and amount > 0
                          and source not in ('referral', 'adjustment')))::integer as progress
    from profiles p where p.referred_by = auth.uid()) t;
$$;

-- ---------------------------------------------------------------- grants
revoke all on function public._notify_withdrawal(), public._notify_referral()
  from public, anon, authenticated;
revoke execute on function public.my_notifications(), public.mark_notifications_read(),
  public.admin_broadcast(text, text), public.redeem_promo(text),
  public.admin_create_promo(text, integer, integer, integer), public.admin_promos(),
  public.admin_find_players(text), public.admin_player(uuid),
  public.admin_adjust_coins(uuid, integer, text), public.extra_spin_available(),
  public.spin_wheel_extra(), public.admin_set_config(text, text),
  public.update_profile(text, text), public.my_invites()
  from public, anon;
grant execute on function public.my_notifications(), public.mark_notifications_read(),
  public.admin_broadcast(text, text), public.redeem_promo(text),
  public.admin_create_promo(text, integer, integer, integer), public.admin_promos(),
  public.admin_find_players(text), public.admin_player(uuid),
  public.admin_adjust_coins(uuid, integer, text), public.extra_spin_available(),
  public.spin_wheel_extra(), public.admin_set_config(text, text),
  public.update_profile(text, text), public.my_invites()
  to authenticated;
revoke execute on function public.get_app_config() from public;
grant execute on function public.get_app_config() to anon, authenticated;
