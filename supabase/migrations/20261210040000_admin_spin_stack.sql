-- Owner tools (admin panel), the daily Lucky Spin, and the Stack game.
-- Mirrors Economy.spinCoins / Economy.spinWeights in the app.

-- ---------------------------------------------------------------- admins
-- Accounts listed here see the in-app admin panel. Add one with:
--   insert into public.admins (user_id)
--     select id from auth.users where email = 'owner@example.com';
create table public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.admins enable row level security;
revoke all on public.admins from anon, authenticated;

-- Every admin action is recorded (who, what, when).
create table public.admin_log (
  id bigint generated always as identity primary key,
  admin_id uuid not null,
  action text not null,
  target text not null,
  detail jsonb,
  created_at timestamptz not null default now()
);
alter table public.admin_log enable row level security;
revoke all on public.admin_log from anon, authenticated;

create function public._require_admin() returns uuid
language plpgsql stable security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null or not exists (select 1 from admins where user_id = uid) then
    raise exception 'forbidden';
  end if;
  return uid;
end $$;

-- Lets the app decide whether to show the admin entry. Says nothing more.
create function public.am_i_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from admins where user_id = auth.uid());
$$;

create function public.admin_stats() returns json
language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_admin();
  return json_build_object(
    'users', (select count(*) from profiles),
    'new_today', (select count(*) from profiles where created_at >= current_date),
    'active_today', (select count(distinct user_id) from coin_ledger
                     where created_at >= current_date and amount > 0),
    'coins_today', (select coalesce(sum(amount), 0) from coin_ledger
                    where created_at >= current_date and amount > 0
                      and source not in ('withdrawal', 'adjustment')),
    'coins_outstanding', (select coalesce(sum(amount), 0) from coin_ledger),
    'pending_count', (select count(*) from withdrawals
                      where status in ('pending', 'reviewing', 'approved')),
    'pending_cents', (select coalesce(sum(usd_cents), 0) from withdrawals
                      where status in ('pending', 'reviewing', 'approved')),
    'paid_cents', (select coalesce(sum(usd_cents), 0) from withdrawals
                   where status = 'paid'));
end $$;

-- Withdrawals with what the owner needs to judge them: account age, what
-- the coins came from, earlier payouts, and accounts paying to the same
-- address (a common sign of one person farming many accounts).
create function public.admin_withdrawals(p_status text default 'open') returns json
language plpgsql stable security definer set search_path = public as $$
begin
  perform _require_admin();
  return (
    select coalesce(json_agg(row_to_json(t) order by t.created_at), '[]'::json) from (
      select w.id, w.user_id, w.coins, w.usd_cents, w.method, w.reward_brand,
             w.destination, w.status, w.reject_reason, w.created_at,
             coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
             p.is_banned,
             (current_date - p.created_at::date) as account_days,
             (select coalesce(json_object_agg(src, total), '{}'::json) from (
                select l.source as src, sum(l.amount)::integer as total
                from coin_ledger l
                where l.user_id = w.user_id and l.amount > 0
                  and l.source not in ('withdrawal', 'adjustment')
                group by l.source) e) as earned_by_source,
             (select count(*) from withdrawals x
               where x.user_id = w.user_id and x.status = 'paid')::integer as paid_before,
             (select count(distinct x.user_id) from withdrawals x
               where lower(x.destination) = lower(w.destination)
                 and x.user_id <> w.user_id)::integer as same_destination_users
      from withdrawals w join profiles p on p.id = w.user_id
      where case p_status
              when 'open' then w.status in ('pending', 'reviewing', 'approved')
              when 'all' then true
              else w.status = p_status end
      order by w.created_at
      limit 200) t);
end $$;

-- Moves a withdrawal forward. Rejecting refunds the coins. Paid and
-- rejected are final.
create function public.admin_update_withdrawal(
  p_id uuid, p_status text, p_reason text default null) returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin(); w withdrawals;
begin
  select * into w from withdrawals where id = p_id for update;
  if not found then raise exception 'not_found'; end if;
  if w.status in ('paid', 'rejected') then raise exception 'already_final'; end if;
  if p_status not in ('reviewing', 'approved', 'paid', 'rejected') then
    raise exception 'bad_status';
  end if;
  if p_status = 'rejected' and coalesce(trim(p_reason), '') = '' then
    raise exception 'reason_required';
  end if;

  update withdrawals
    set status = p_status,
        reject_reason = case when p_status = 'rejected' then trim(p_reason) end,
        updated_at = now()
    where id = p_id;
  if p_status = 'rejected' then
    insert into coin_ledger (user_id, amount, source, ref)
      values (w.user_id, w.coins, 'adjustment', 'refund:' || w.id);
  end if;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'withdrawal_' || p_status, p_id::text,
            jsonb_build_object('from', w.status, 'reason', p_reason));
end $$;

-- Ban or unban a player. Banned players can't earn or cash out
-- (_require_user) and drop off the leaderboard.
create function public.admin_set_banned(p_user uuid, p_banned boolean, p_reason text default null)
returns void
language plpgsql security definer set search_path = public as $$
declare aid uuid := _require_admin();
begin
  if p_user = aid then raise exception 'cannot_ban_self'; end if;
  update profiles set is_banned = p_banned where id = p_user;
  if not found then raise exception 'not_found'; end if;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, case when p_banned then 'ban' else 'unban' end, p_user::text,
            jsonb_build_object('reason', p_reason));
end $$;

-- ---------------------------------------------------------------- lucky spin
-- One free spin per UTC day. The server draws the prize; the app only
-- animates the wheel to the slot it is told.
create function public._spin_slots() returns table (slot integer, coins integer, weight integer)
language sql immutable as $$
  values (0, 5, 30), (1, 10, 25), (2, 15, 18), (3, 20, 12),
         (4, 30, 8), (5, 50, 4), (6, 100, 2), (7, 500, 1);
$$;

create function public.spin_available() returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and not exists (
    select 1 from coin_ledger
    where user_id = auth.uid() and source = 'daily' and ref = 'spin:' || current_date);
$$;

create function public.spin_wheel() returns json
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := _require_user();
  v_ref text := 'spin:' || current_date;
  total integer;
  pick numeric;
  s record;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  if exists (select 1 from coin_ledger where user_id = uid and source = 'daily' and ref = v_ref) then
    raise exception 'already_spun';
  end if;
  select sum(weight) into total from _spin_slots();
  pick := random() * total;
  for s in select * from _spin_slots() order by slot loop
    pick := pick - s.weight;
    exit when pick < 0;
  end loop;
  insert into coin_ledger (user_id, amount, source, ref) values (uid, s.coins, 'daily', v_ref);
  return json_build_object('slot', s.slot, 'coins', s.coins);
end $$;

-- ---------------------------------------------------------------- stack game
create or replace function public.start_game(p_game text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory', 'color_match', 'coin_catch', 'stack') then
    raise exception 'unknown_game';
  end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

-- ---------------------------------------------------------------- grants
revoke all on function public._require_admin(), public._spin_slots() from public, anon, authenticated;
revoke execute on function public.am_i_admin(), public.admin_stats(),
  public.admin_withdrawals(text), public.admin_update_withdrawal(uuid, text, text),
  public.admin_set_banned(uuid, boolean, text), public.spin_available(), public.spin_wheel()
  from public, anon;
grant execute on function public.am_i_admin(), public.admin_stats(),
  public.admin_withdrawals(text), public.admin_update_withdrawal(uuid, text, text),
  public.admin_set_banned(uuid, boolean, text), public.spin_available(), public.spin_wheel()
  to authenticated;
