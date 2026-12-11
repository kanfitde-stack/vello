-- Private owner notes on a player (e.g. "checked, real person" or "watch
-- offers"). Only reachable through admin RPCs; players never see them.
create table if not exists public.admin_notes (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  note text not null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);
alter table public.admin_notes enable row level security;

create or replace function public.admin_set_note(p_user uuid, p_note text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  aid uuid := _require_admin();
  v text := left(trim(coalesce(p_note, '')), 1000);
begin
  if not exists (select 1 from profiles where id = p_user) then
    raise exception 'not_found';
  end if;
  insert into admin_notes (user_id, note, updated_at, updated_by)
    values (p_user, v, now(), aid)
  on conflict (user_id) do update
    set note = excluded.note, updated_at = now(), updated_by = aid;
  insert into admin_log (admin_id, action, target, detail)
    values (aid, 'note', p_user::text, jsonb_build_object('length', length(v)));
end $$;

revoke all on function public.admin_set_note(uuid, text) from public, anon;
grant execute on function public.admin_set_note(uuid, text) to authenticated;

create or replace function public.admin_player(p_user uuid) returns json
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
    'games', (select count(*) from game_sessions where user_id = p.id and finished_at is not null),
    'note', (select n.note from admin_notes n where n.user_id = p.id))
    from profiles p join auth.users u on u.id = p.id where p.id = p_user);
end $$;
