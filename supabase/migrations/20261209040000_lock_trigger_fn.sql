-- handle_new_user only runs as the auth.users trigger; nobody calls it via the API.
revoke execute on function public.handle_new_user() from public, anon, authenticated;
