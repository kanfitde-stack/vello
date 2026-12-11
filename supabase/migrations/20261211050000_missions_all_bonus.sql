-- Finishing all of today's missions pays a +20 bonus once a day, added to
-- the claim of the last mission. Must match Economy.allMissionsBonus.
create or replace function public.claim_mission(p_id text)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  m record;
  v_ref text;
  done integer;
  total integer;
  bonus integer := 0;
begin
  perform pg_advisory_xact_lock(hashtext(uid::text));
  select * into m from _missions() x where x.id = p_id;
  if not found then raise exception 'unknown_mission'; end if;
  v_ref := 'mission:' || p_id || ':' || current_date;
  if exists (select 1 from coin_ledger where user_id = uid and source = 'daily' and ref = v_ref) then
    return 0;
  end if;
  if _mission_progress(uid, p_id) < m.goal then return 0; end if;
  insert into coin_ledger (user_id, amount, source, ref) values (uid, m.coins, 'daily', v_ref);

  select count(*) into total from _missions();
  select count(*) into done from coin_ledger
    where user_id = uid and source = 'daily'
      and ref in (select 'mission:' || x.id || ':' || current_date from _missions() x);
  if done >= total and not exists (
    select 1 from coin_ledger where user_id = uid and source = 'daily'
      and ref = 'missions_all:' || current_date) then
    bonus := 20;
    insert into coin_ledger (user_id, amount, source, ref)
      values (uid, bonus, 'daily', 'missions_all:' || current_date);
  end if;
  return m.coins + bonus;
end $$;
