/// Fixed, published conversion rules. These must match the values in
/// `supabase/migrations/*_init.sql`, which is the source of truth on the server.
class Economy {
  Economy._();

  /// 1,000 coins = 1 USD. Fixed ratio (store rules require it).
  static const int coinsPerUsd = 1000;

  /// Minimum cash out: 10 USD.
  static const int minWithdrawCoins = 10000;

  /// Max coins a single game round can award.
  static const int maxCoinsPerRound = 20;

  /// Max coins all games together can award per day.
  static const int dailyGameCap = 300;

  /// Rewarded video ads.
  static const int coinsPerAd = 5;
  static const int adsPerDay = 10;

  /// Daily login bonus for day 1 of a streak.
  static const int dailyBonus = 10;

  /// Daily check-in rewards for streak days 1..7. Missing a day starts over
  /// at day 1; after day 7 the cycle starts again.
  static const dailyStreakCoins = <int>[10, 15, 20, 25, 30, 40, 60];

  static int dailyCoinsForDay(int day) =>
      dailyStreakCoins[(day - 1).clamp(0, dailyStreakCoins.length - 1)];

  /// Daily missions (id, goal, reward). Progress counts today only (UTC on
  /// the server). Mirrored in the SQL function `daily_missions`.
  static const missions = <(String, int, int)>[
    ('play_3', 3, 15),
    ('ads_2', 2, 10),
    ('earn_100', 100, 20),
  ];

  static double coinsToUsd(int coins) => coins / coinsPerUsd;

  /// Coins for a finished game round: one coin per 5 points, capped.
  static int coinsForScore(int score) {
    if (score <= 0) return 0;
    final coins = score ~/ 5;
    return coins > maxCoinsPerRound ? maxCoinsPerRound : coins;
  }
}
