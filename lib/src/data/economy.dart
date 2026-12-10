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

  /// Daily login bonus.
  static const int dailyBonus = 10;

  static double coinsToUsd(int coins) => coins / coinsPerUsd;

  /// Coins for a finished game round: one coin per 5 points, capped.
  static int coinsForScore(int score) {
    if (score <= 0) return 0;
    final coins = score ~/ 5;
    return coins > maxCoinsPerRound ? maxCoinsPerRound : coins;
  }
}
