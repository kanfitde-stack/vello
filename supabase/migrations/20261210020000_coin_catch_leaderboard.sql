-- Coin Catch game and the weekly leaderboard.

create or replace function public.start_game(p_game text) returns uuid
language plpgsql security definer set search_path = public as $$
declare uid uuid := _require_user(); sid uuid;
begin
  if p_game not in ('tap_rush', 'memory', 'color_match', 'coin_catch') then
    raise exception 'unknown_game';
  end if;
  insert into game_sessions (user_id, game) values (uid, p_game) returning id into sid;
  return sid;
end $$;

-- Top 50 by coins earned since Monday 00:00 UTC (earnings only: no
-- withdrawals or admin adjustments), plus the caller's own row. Players
-- appear by display name or an anonymous handle, never by email.
create function public.weekly_leaderboard() returns json
language sql stable security definer set search_path = public as $$
  with week as (
    select l.user_id, sum(l.amount)::integer as coins
    from coin_ledger l
    join profiles p on p.id = l.user_id and not p.is_banned
    where l.amount > 0
      and l.source not in ('adjustment', 'withdrawal')
      and l.created_at >= date_trunc('week', now())
    group by l.user_id
  ),
  ranked as (
    select w.*, (rank() over (order by w.coins desc))::integer as rank from week w
  )
  select coalesce(json_agg(row_to_json(t) order by t.rank), '[]'::json) from (
    select r.rank,
           coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
           r.coins,
           (select coalesce(sum(amount), 0)::integer from coin_ledger x
             where x.user_id = r.user_id and x.amount > 0 and x.source <> 'adjustment') as total_earned,
           r.user_id = auth.uid() as is_me
    from ranked r join profiles p on p.id = r.user_id
    where r.rank <= 50 or r.user_id = auth.uid()
  ) t;
$$;

revoke execute on function public.weekly_leaderboard() from public, anon;
grant execute on function public.weekly_leaderboard() to authenticated;
