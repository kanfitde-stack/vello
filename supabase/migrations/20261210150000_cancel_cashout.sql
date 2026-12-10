-- Players can cancel a cash out while it is still pending (coins come back),
-- and can have at most 3 open requests at a time.

create or replace function public.cancel_withdrawal(p_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare uid uuid := _require_user(); w withdrawals;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into w from withdrawals where id = p_id and user_id = uid for update;
  if not found then raise exception 'not_found'; end if;
  if w.status <> 'pending' then raise exception 'already_final'; end if;
  update withdrawals
    set status = 'rejected', reject_reason = 'cancelled_by_player', updated_at = now()
    where id = p_id;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, w.coins, 'adjustment', 'refund:' || w.id);
  return w.coins;
end $$;
revoke all on function public.cancel_withdrawal(uuid) from public, anon;
grant execute on function public.cancel_withdrawal(uuid) to authenticated;

-- No "rejected" message for a cancel the player did themselves.
create or replace function public._notify_withdrawal()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status is distinct from old.status and new.status in ('paid', 'rejected')
     and coalesce(new.reject_reason, '') <> 'cancelled_by_player' then
    insert into notifications (user_id, kind, data) values (
      new.user_id, 'cashout_' || new.status,
      jsonb_build_object('usd_cents', new.usd_cents, 'brand', new.reward_brand,
                         'reason', new.reject_reason));
  end if;
  return new;
end $$;

create or replace function public.request_withdrawal(p_coins integer, p_method text,
  p_destination text, p_brand text default null)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare uid uuid := _require_user(); wid uuid;
begin
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'login_required';
  end if;
  perform pg_advisory_xact_lock(hashtext(uid::text));
  if p_coins < 10000 then raise exception 'below_minimum'; end if;
  if p_method not in ('paypal', 'gift_card') then raise exception 'bad_method'; end if;
  if (p_method = 'paypal') <> (coalesce(p_brand, 'paypal') = 'paypal') then
    raise exception 'bad_method';
  end if;
  if p_destination !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'bad_destination'; end if;
  if (select count(*) from withdrawals where user_id = uid
      and status in ('pending', 'reviewing', 'approved')) >= 3 then
    raise exception 'too_many_requests';
  end if;
  if _balance(uid) < p_coins then raise exception 'insufficient_balance'; end if;
  insert into withdrawals (user_id, coins, usd_cents, method, destination, reward_brand)
    values (uid, p_coins, p_coins / 10, p_method, trim(p_destination), p_brand)
    returning id into wid;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, -p_coins, 'withdrawal', wid::text);
  return wid;
end $$;
