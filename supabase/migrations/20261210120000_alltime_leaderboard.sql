-- All-time leaderboard: same shape as weekly_leaderboard, coins earned ever.
create or replace function public.alltime_leaderboard()
returns json
language sql
stable
security definer
set search_path = public
as $$
  with total as (
    select l.user_id, sum(l.amount)::integer as coins
    from coin_ledger l
    join profiles p on p.id = l.user_id and not p.is_banned
    where l.amount > 0 and l.source not in ('adjustment', 'withdrawal')
    group by l.user_id
  ),
  ranked as (
    select t.*, (rank() over (order by t.coins desc))::integer as rank from total t
  )
  select coalesce(json_agg(row_to_json(x) order by x.rank), '[]'::json) from (
    select r.rank,
           coalesce(p.display_name, 'player_' || substr(md5(p.id::text), 1, 5)) as handle,
           r.coins,
           r.coins as total_earned,
           r.user_id = auth.uid() as is_me
    from ranked r join profiles p on p.id = r.user_id
    where r.rank <= 50 or r.user_id = auth.uid()
  ) x;
$$;
revoke all on function public.alltime_leaderboard() from public, anon;
grant execute on function public.alltime_leaderboard() to authenticated;
