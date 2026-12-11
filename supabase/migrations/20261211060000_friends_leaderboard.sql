-- This week's board among friends only: you, the players you invited and
-- the player who invited you. Same row shape as weekly_leaderboard.
create or replace function public.friends_leaderboard()
returns json
language sql
stable
security definer
set search_path = public
as $$
  with circle as (
    select auth.uid() as id
    union select p.id from profiles p where p.referred_by = auth.uid()
    union select p.referred_by from profiles p
      where p.id = auth.uid() and p.referred_by is not null
  ),
  week as (
    select c.id as user_id,
           coalesce((select sum(l.amount) from coin_ledger l
                     where l.user_id = c.id and l.amount > 0
                       and l.source not in ('adjustment', 'withdrawal')
                       and l.created_at >= date_trunc('week', now())), 0)::integer as coins
    from circle c
    join profiles p on p.id = c.id and not p.is_banned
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
  ) t
  where auth.uid() is not null;
$$;

revoke all on function public.friends_leaderboard() from public, anon;
grant execute on function public.friends_leaderboard() to authenticated;
