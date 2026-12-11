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

  /// Extra coins for finishing all of today's missions (server: claim_mission).
  static const int allMissionsBonus = 20;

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

  /// Lucky spin: one free spin per day. Slot i pays [spinCoins][i] with
  /// probability [spinWeights][i] percent. The server draws the slot
  /// (SQL `_spin_slots`); the app only animates to it.
  static const spinCoins = <int>[5, 10, 15, 20, 30, 50, 100, 500];
  static const spinWeights = <int>[30, 25, 18, 12, 8, 4, 2, 1];

  /// Chance of each spin prize in percent (same order as [spinCoins]).
  static List<double> spinChances() {
    final total = spinWeights.fold(0, (a, b) => a + b);
    return [for (final w in spinWeights) w * 100 / total];
  }

  /// Slot for a roll in [0, 100). Used by demo mode.
  static int pickSpinSlot(double roll) {
    var left = roll;
    for (var i = 0; i < spinWeights.length; i++) {
      left -= spinWeights[i];
      if (left < 0) return i;
    }
    return spinWeights.length - 1;
  }

  /// Achievements (id, goal, reward), one-time. Mirrored in the SQL
  /// function `_achievements`.
  static const achievements = <(String, int, int)>[
    ('first_game', 1, 10),
    ('games_50', 50, 100),
    ('streak_7', 1, 50),
    ('earn_1k', 1000, 25),
    ('earn_10k', 10000, 150),
    ('first_cashout', 1, 100),
    ('invite_1', 1, 50),
    ('invite_5', 5, 300),
    ('spin_7', 7, 30),
    ('ads_25', 25, 30),
    ('offer_1', 1, 50),
    ('games_100', 100, 150),
    ('weekly_1', 1, 50),
    ('gotd_7', 7, 40),
    ('all_games', 9, 75),
    ('sharp_eye', 20, 40),
  ];

  static double coinsToUsd(int coins) => coins / coinsPerUsd;

  /// Coins for a finished game round: one coin per 5 points, capped.
  static int coinsForScore(int score) {
    if (score <= 0) return 0;
    final coins = score ~/ 5;
    return coins > maxCoinsPerRound ? maxCoinsPerRound : coins;
  }
}
