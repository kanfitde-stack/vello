-- Privacy: a player can stay on the boards (rank and coins count) but show
-- as an anonymous "player_xxxxx" with no public card.
alter table public.profiles add column if not exists hide_on_boards boolean not null default false;

create or replace function public._board_handle(p_id uuid, p_name text, p_hidden boolean)
returns text
language sql
immutable
as $$
  select case when p_hidden or p_name is null
              then 'player_' || substr(md5(p_id::text), 1, 5)
              else p_name end;
$$;

create or replace function public.set_board_privacy(p_hide boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare uid uuid := _require_user();
begin
  update profiles set hide_on_boards = coalesce(p_hide, false) where id = uid;
end $$;

revoke all on function public.set_board_privacy(boolean) from public, anon;
grant execute on function public.set_board_privacy(boolean) to authenticated;

create or replace function public.my_profile()
returns json
language sql
stable security definer
set search_path to 'public'
as $$
  select json_build_object(
    'referral_code', p.referral_code,
    'display_name', p.display_name,
    'avatar', p.avatar,
    'referred_by_code', (select r.referral_code from profiles r where r.id = p.referred_by),
    'total_earned', (select coalesce(sum(amount), 0) from coin_ledger
                     where user_id = p.id and amount > 0 and source <> 'adjustment'),
    'games_played', (select count(*) from game_sessions
                     where user_id = p.id and finished_at is not null),
    'joined_at', p.created_at,
    'hide_on_boards', p.hide_on_boards)
  from profiles p where p.id = auth.uid();
$$;

create or replace function public.weekly_leaderboard()
returns json
language sql
stable security definer
set search_path to 'public'
as $$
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
           _board_handle(p.id, p.display_name, p.hide_on_boards) as handle,
           r.coins,
           (select coalesce(sum(amount), 0)::integer from coin_ledger x
             where x.user_id = r.user_id and x.amount > 0 and x.source <> 'adjustment') as total_earned,
           r.user_id = auth.uid() as is_me
    from ranked r join profiles p on p.id = r.user_id
    where r.rank <= 50 or r.user_id = auth.uid()
  ) t;
$$;

create or replace function public.alltime_leaderboard()
returns json
language sql
stable security definer
set search_path to 'public'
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
           _board_handle(p.id, p.display_name, p.hide_on_boards) as handle,
           r.coins,
           r.coins as total_earned,
           r.user_id = auth.uid() as is_me
    from ranked r join profiles p on p.id = r.user_id
    where r.rank <= 50 or r.user_id = auth.uid()
  ) x;
$$;

create or replace function public.friends_leaderboard()
returns json
language sql
stable security definer
set search_path to 'public'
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
           _board_handle(p.id, p.display_name, p.hide_on_boards) as handle,
           r.coins,
           (select coalesce(sum(amount), 0)::integer from coin_ledger x
             where x.user_id = r.user_id and x.amount > 0 and x.source <> 'adjustment') as total_earned,
           r.user_id = auth.uid() as is_me
    from ranked r join profiles p on p.id = r.user_id
  ) t
  where auth.uid() is not null;
$$;

-- Hidden players have no public card (they still see their own).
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
    and (p.id = uid or not p.hide_on_boards)
    and (lower(p.display_name) = lower(trim(p_handle))
         or (p.display_name is null
             and 'player_' || substr(md5(p.id::text), 1, 5) = trim(p_handle))
         or (p.id = uid
             and _board_handle(p.id, p.display_name, p.hide_on_boards) = trim(p_handle)))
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
