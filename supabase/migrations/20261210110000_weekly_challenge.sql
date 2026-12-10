-- Weekly challenge: play 30 real rounds (score > 0, at least 15 s) between
-- Monday and Sunday (UTC), then claim 100 coins once per week.

create or replace function public._weekly_rounds(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::int from game_sessions
  where user_id = p_user and finished_at is not null
    and finished_at >= date_trunc('week', now())
    and score > 0 and finished_at - started_at >= interval '15 seconds';
$$;
revoke all on function public._weekly_rounds(uuid) from public, anon, authenticated;

create or replace function public.weekly_challenge()
returns json
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  wk text := to_char(now(), 'IYYY-IW');
begin
  return json_build_object(
    'goal', 30,
    'reward', 100,
    'rounds', _weekly_rounds(uid),
    'claimed', exists (select 1 from coin_ledger
                       where user_id = uid and ref = 'weekly:' || wk),
    'ends_at', date_trunc('week', now()) + interval '7 days');
end $$;

create or replace function public.claim_weekly_challenge()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  wk text := to_char(now(), 'IYYY-IW');
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  if exists (select 1 from coin_ledger where user_id = uid and ref = 'weekly:' || wk) then
    raise exception 'already_claimed';
  end if;
  if _weekly_rounds(uid) < 30 then raise exception 'not_ready'; end if;
  insert into coin_ledger (user_id, amount, source, ref)
    values (uid, 100, 'daily', 'weekly:' || wk);
  return 100;
end $$;

revoke all on function public.weekly_challenge() from public, anon;
revoke all on function public.claim_weekly_challenge() from public, anon;
grant execute on function public.weekly_challenge() to authenticated;
grant execute on function public.claim_weekly_challenge() to authenticated;
