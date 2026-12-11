# Vello

Play-and-earn mobile app for Android and iOS. Users collect coins from mini-games,
paid surveys and offers, then cash out by PayPal or gift card (1,000 coins = \$1,
minimum \$10). Free to play: no deposits, no wagering.

## Stack

- **App:** Flutter (one codebase for Android + iOS), `go_router`, Arabic + English.
- **Backend:** Supabase (Postgres + Auth + Edge Functions).
- **Surveys / offers:** provider offerwalls (to be chosen) that credit coins through
  `supabase/functions/offerwall-postback`.
- **Rewarded ads:** Google AdMob (`google_mobile_ads`), credited by the
  `supabase/functions/admob-ssv` server-side verification callback. The ids in the
  code are Google's public test ids.
- **Sign-in:** Supabase Auth: email code, Google and Apple (OAuth redirect to
  `app.vello://login-callback`). Enable the providers in the Supabase dashboard.

## Run

```bash
flutter pub get
flutter run                         # real backend (Supabase project bysglixtizymdgcxnuhl) + login
flutter run --dart-define=DEMO=true # demo mode: in-memory backend, fake coins
flutter test
```

## Layout

```
lib/
  main.dart                     picks Supabase or demo backend
  src/app.dart                  router, theme, locales
  src/data/economy.dart         coin rules (mirror of the SQL)
  src/data/rewards_repository.dart  Demo + Supabase backends
  src/games/tap_rush_screen.dart    first mini-game
  src/screens/                  home, games, earn, wallet, withdraw
supabase/
  migrations/                   schema, RLS, server-side coin functions
  functions/offerwall-postback/ provider postback (HMAC-verified)
```

## Screens

Onboarding (3 pages) · Login (email code, Google, Apple) · Home (stories row, balance, 7-day check-in, top offers,
game posters, lucky spin) · Games (Tap Rush, Memory Cards, Color Match, Coin Catch, Stack) · Earn ("Play & earn" game offers with
per-step rewards like "reach level 15: +900", surveys, rewarded ads) · Wallet (history, cash-out status) · Rewards store (PayPal, Amazon,
Google Play, App Store, Steam, Visa; \$10-\$100) · Profile (stats, invite code,
help/FAQ) · Notifications · Owner panel (Settings, admins only).

## Game offers ("Play & earn")

The biggest earner, as in other play-to-earn apps: the user installs a real
store game (shooters, strategy, sandbox...) and gets coins for each goal
reached, e.g. install +50, level 5 +300, level 15 +900. The list, artwork,
goals and payouts come from an offerwall provider (AdGem, ayeT-Studios, Tapjoy,
Adjoe...) once a publisher account exists; the provider tracks the install and
sends a signed postback per goal to `offerwall-postback`. Demo mode shows a
preview catalog (`demoGameOffers`) with no logos.

## Coin rules (server is the source of truth)

| Rule | Value |
|---|---|
| Conversion | 1,000 coins = \$1 |
| Minimum withdrawal | 10,000 coins (\$10) |
| Game round | 1 coin per 5 points, max 20 |
| Games per day | max 300 coins |
| Daily bonus | 10 to 60 coins (7-day streak) |
| Lucky spin | 1 free spin a day: 5 to 500 coins, server draws the prize |
| Rewarded ad | 5 coins, max 10 a day |
| Referral | 200 coins each, once the invited friend earns 1,000 |

The app never adds coins itself. Every change is a Postgres function with its own
checks (session validity, round length, score rate, daily cap, balance lock), and
survey/offer coins only come from the signed provider postback.

## Before launch

- Enable Google and Apple providers in Supabase Auth (client ids from Google
  Cloud and Apple Developer).
- Replace AdMob test ids with Vello's own and set the SSV callback URL.
- Pick and integrate survey + offerwall providers.
- Payout fulfilment (PayPal Payouts / gift-card provider). Needs a business
  account. Until then the owner pays by hand and marks requests paid in the
  in-app Owner panel.
- Play Integrity / App Attest, rewarded ads, privacy policy and terms.

## Owner panel

Settings shows "Owner panel" only to accounts in the `admins` table (the
server checks every call; others get `forbidden`). It lists open cash out
requests with account age, where the coins came from, earlier payouts and
other accounts paying to the same address, plus buttons to mark paid, reject
(refunds the coins, the player sees the reason), approve, or ban. Every action
is written to `admin_log`. Make an account an owner in the SQL editor:

```sql
insert into public.admins (user_id)
  select id from auth.users where email = 'you@example.com';
```
