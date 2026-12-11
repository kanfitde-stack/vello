-- Performance pass (Supabase advisors, Dec 11):
-- 1. RLS policies call auth.uid() once per query instead of once per row.
-- 2. Indexes for foreign keys that had none.
-- 3. Leaderboards and admin charts scan the ledger by time for everyone.
alter policy "own profile" on public.profiles using (id = (select auth.uid()));
alter policy "own ledger" on public.coin_ledger using (user_id = (select auth.uid()));
alter policy "own games" on public.game_sessions using (user_id = (select auth.uid()));
alter policy "own withdrawals" on public.withdrawals using (user_id = (select auth.uid()));

create index if not exists admin_notes_updated_by_idx on public.admin_notes (updated_by);
create index if not exists profiles_referred_by_idx on public.profiles (referred_by);
create index if not exists promo_redemptions_user_idx on public.promo_redemptions (user_id);
create index if not exists support_tickets_user_idx on public.support_tickets (user_id, created_at desc);
create index if not exists coin_ledger_created_idx on public.coin_ledger (created_at desc) where amount > 0;
