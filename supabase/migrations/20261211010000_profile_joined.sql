-- my_profile now also returns when the player joined (profile "Member since").
create or replace function public.my_profile()
returns json
language sql
stable
security definer
set search_path = public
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
    'joined_at', p.created_at)
  from profiles p where p.id = auth.uid();
$$;
