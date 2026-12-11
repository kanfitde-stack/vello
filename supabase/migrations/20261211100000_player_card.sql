-- Public card for a player on the leaderboard: only what the board already
-- implies (handle, avatar, lifetime coins for the level) plus a few game
-- stats. No email, id, balance or cash outs.
create or replace function public.player_card(p_handle text)
returns json
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  uid uuid := _require_user();
  pid uuid;
begin
  select p.id into pid from profiles p
  where not p.is_banned
    and (lower(p.display_name) = lower(trim(p_handle))
         or (p.display_name is null
             and 'player_' || substr(md5(p.id::text), 1, 5) = trim(p_handle)))
  limit 1;
  if pid is null then return null; end if;
  return (select json_build_object(
    'handle', coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)),
    'avatar', p.avatar,
    'joined_at', p.created_at,
    'total_earned', (select coalesce(sum(amount), 0) from coin_ledger
                     where user_id = p.id and amount > 0
                       and source not in ('adjustment', 'withdrawal')),
    'games', (select count(*) from game_sessions
              where user_id = p.id and finished_at is not null),
    'achievements', (select count(*) from coin_ledger
                     where user_id = p.id and ref like 'ach:%'),
    'is_me', p.id = uid)
    from profiles p where p.id = pid);
end $$;

revoke all on function public.player_card(text) from public, anon;
grant execute on function public.player_card(text) to authenticated;
