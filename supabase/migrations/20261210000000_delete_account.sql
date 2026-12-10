-- In-app account deletion (required by Apple and Google Play).
-- Removes the auth user; profiles, ledger, games and withdrawals cascade.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_signed_in'; end if;
  -- People this user invited keep their accounts, just without the link.
  update public.profiles set referred_by = null where referred_by = uid;
  delete from auth.users where id = uid;
end $$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
