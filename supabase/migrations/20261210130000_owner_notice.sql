-- A short notice from the owner shown on every player's home screen
-- (maintenance, events). Empty text hides it.
create or replace function public.admin_set_notice(p_text text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  aid uuid := _require_admin();
  v text := btrim(coalesce(p_text, ''));
begin
  if length(v) > 200 then raise exception 'bad_message'; end if;
  insert into app_config values ('notice', v)
    on conflict (key) do update set value = excluded.value;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'notice', 'all', jsonb_build_object('text', v));
end $$;
revoke all on function public.admin_set_notice(text) from public, anon;
grant execute on function public.admin_set_notice(text) to authenticated;
