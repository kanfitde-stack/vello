# Vello

Play-and-earn mobile app for Android and iOS. Users collect coins from mini-games,
paid surveys and offers, then cash out by PayPal or gift card (1,000 coins = \$1,
minimum \$1). Free to play: no deposits, no wagering.

## Stack

- **App:** Flutter (one codebase for Android + iOS), `go_router`, Arabic + English.
- **Backend:** Supabase (Postgres + Auth + Edge Functions).
- **Surveys / offers:** provider offerwalls (to be chosen) that credit coins through
  `supabase/functions/offerwall-postback`.

## Run

```bash
flutter pub get
flutter run                       # demo mode: in-memory backend, fake coins
flutter run \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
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

## Coin rules (server is the source of truth)

| Rule | Value |
|---|---|
| Conversion | 1,000 coins = \$1 |
| Minimum withdrawal | 1,000 coins |
| Game round | 1 coin per 5 points, max 20 |
| Games per day | max 300 coins |
| Daily bonus | 10 coins |

The app never adds coins itself. Every change is a Postgres function with its own
checks (session validity, round length, score rate, daily cap, balance lock), and
survey/offer coins only come from the signed provider postback.

## Before launch

- Real sign-in (Apple / Google) instead of anonymous auth; block withdrawals for
  anonymous accounts.
- Pick and integrate survey + offerwall providers.
- Payout fulfilment (PayPal Payouts / gift-card provider) and an admin screen for
  reviewing withdrawals. Needs a business account.
- Play Integrity / App Attest, rewarded ads, privacy policy and terms.
