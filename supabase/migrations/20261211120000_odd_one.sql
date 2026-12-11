-- Odd One Out: a new 30 second game. Same pay rules as other rounds
-- (finish_game), it only needs to be an allowed game id.
create or replace function public.start_game(p_game text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory', 'color_match', 'coin_catch', 'stack',
                    'quick_math', 'reaction', 'pattern', 'number_rush', 'odd_one') then
    raise exception 'unknown_game';
  end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

revoke all on function public.start_game(text) from public, anon;
grant execute on function public.start_game(text) to authenticated;
