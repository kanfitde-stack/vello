enum CoinSource {
  game,
  survey,
  offer,
  ad,
  daily,
  referral,
  withdrawal,
  adjustment,
}

class LedgerEntry {
  const LedgerEntry({
    required this.amount,
    required this.source,
    required this.createdAt,
    this.note,
  });

  final int amount;
  final CoinSource source;
  final DateTime createdAt;
  final String? note;

  factory LedgerEntry.fromMap(Map<String, dynamic> m) => LedgerEntry(
    amount: m['amount'] as int,
    source: CoinSource.values.byName(m['source'] as String),
    createdAt: DateTime.parse(m['created_at'] as String),
    note: m['ref'] as String?,
  );
}

enum PayoutMethod { paypal, giftCard }

enum WithdrawalStatus { pending, reviewing, approved, paid, rejected }

class Withdrawal {
  const Withdrawal({
    required this.id,
    required this.coins,
    required this.method,
    required this.destination,
    required this.status,
    required this.createdAt,
    this.brand,
    this.rejectReason,
  });

  final String id;
  final int coins;
  final PayoutMethod method;
  final String destination;
  final WithdrawalStatus status;
  final DateTime createdAt;
  final String? brand;
  final String? rejectReason;

  static PayoutMethod _method(String s) =>
      s == 'gift_card' ? PayoutMethod.giftCard : PayoutMethod.paypal;

  factory Withdrawal.fromMap(Map<String, dynamic> m) => Withdrawal(
    id: m['id'] as String,
    coins: m['coins'] as int,
    method: _method(m['method'] as String),
    destination: m['destination'] as String,
    status: WithdrawalStatus.values.byName(m['status'] as String),
    createdAt: DateTime.parse(m['created_at'] as String),
    brand: m['reward_brand'] as String?,
    rejectReason: m['reject_reason'] as String?,
  );
}

/// A survey or offer shown in the Earn tab. In production these come from
/// the offerwall/survey provider SDK or API; the provider credits coins to the
/// server through a postback, never through the app.
class EarnTask {
  const EarnTask({
    required this.id,
    required this.title,
    required this.coins,
    required this.minutes,
    required this.isSurvey,
  });

  final String id;
  final String title;
  final int coins;
  final int minutes;
  final bool isSurvey;
}

/// One goal inside a game offer, e.g. "Reach level 10: +800".
///
/// [kind] picks the translated wording (install, level, days, townhall, win,
/// purchase) with [n] filled in. Real offers from a provider carry their own
/// wording in [text], which wins when set.
class OfferStep {
  const OfferStep(this.kind, this.coins, {this.n = 0, this.text});
  final String kind;
  final int n;
  final int coins;
  final String? text;
}

/// A "play a real game and earn" offer, the main earner in apps like this:
/// install a store game, reach goals, get coins for each goal. In production
/// the list, artwork and step wording come from the offerwall provider
/// (AdGem, ayeT-Studios, Tapjoy...) and the provider's postback credits coins.
class GameOffer {
  const GameOffer({
    required this.id,
    required this.title,
    required this.studio,
    required this.genre,
    required this.color,
    required this.steps,
    this.daysToComplete = 30,
    this.doneSteps = 0,
  });

  final String id;
  final String title;
  final String studio;
  final String genre;
  final int color;
  final List<OfferStep> steps;
  final int daysToComplete;
  final int doneSteps;

  int get totalCoins => steps.fold(0, (a, s) => a + s.coins);
  int get earnedCoins => steps.take(doneSteps).fold(0, (a, s) => a + s.coins);
  bool get finished => doneSteps >= steps.length;

  GameOffer withDone(int done) => GameOffer(
    id: id,
    title: title,
    studio: studio,
    genre: genre,
    color: color,
    steps: steps,
    daysToComplete: daysToComplete,
    doneSteps: done,
  );
}

/// One item in the rewards store.
class RewardOption {
  const RewardOption(this.brand, this.label, this.method);
  final String brand;
  final String label;
  final PayoutMethod method;
}

const rewardOptions = <RewardOption>[
  RewardOption('paypal', 'PayPal', PayoutMethod.paypal),
  RewardOption('amazon', 'Amazon', PayoutMethod.giftCard),
  RewardOption('google_play', 'Google Play', PayoutMethod.giftCard),
  RewardOption('apple', 'App Store & iTunes', PayoutMethod.giftCard),
  RewardOption('steam', 'Steam', PayoutMethod.giftCard),
  RewardOption('visa', 'Visa Prepaid', PayoutMethod.giftCard),
];

/// Amounts offered in the store, in USD.
const rewardAmountsUsd = <int>[10, 25, 50, 100];

class Profile {
  const Profile({
    required this.referralCode,
    this.displayName,
    this.referredBy,
    this.totalEarned = 0,
    this.gamesPlayed = 0,
  });

  final String referralCode;
  final String? displayName;
  final String? referredBy;
  final int totalEarned;
  final int gamesPlayed;
}

/// Player level from lifetime coins earned. Cosmetic: a badge and ring
/// colour on the profile and leaderboard; it does not change payouts.
class PlayerTier {
  const PlayerTier(this.key, this.minCoins, this.color);
  final String key;
  final int minCoins;
  final int color;
}

const playerTiers = <PlayerTier>[
  PlayerTier('tier_bronze', 0, 0xFFC0773A),
  PlayerTier('tier_silver', 5000, 0xFFB8C2CC),
  PlayerTier('tier_gold', 20000, 0xFFFFC83D),
  PlayerTier('tier_platinum', 60000, 0xFF22E3F0),
  PlayerTier('tier_diamond', 150000, 0xFFFF2D6F),
];

PlayerTier tierFor(int earned) =>
    playerTiers.lastWhere((t) => earned >= t.minCoins);

PlayerTier? nextTier(int earned) {
  for (final t in playerTiers) {
    if (t.minCoins > earned) return t;
  }
  return null;
}

/// One row of the weekly leaderboard (coins earned since Monday).
class LeaderRow {
  const LeaderRow({
    required this.rank,
    required this.handle,
    required this.coins,
    required this.totalEarned,
    this.isMe = false,
  });

  final int rank;
  final String handle;
  final int coins;
  final int totalEarned;
  final bool isMe;

  factory LeaderRow.fromJson(Map<String, dynamic> m) => LeaderRow(
    rank: (m['rank'] as num).toInt(),
    handle: m['handle'] as String,
    coins: (m['coins'] as num).toInt(),
    totalEarned: (m['total_earned'] as num).toInt(),
    isMe: m['is_me'] as bool? ?? false,
  );
}

/// Daily check-in state: how many streak days are done and whether today's
/// reward was taken.
class DailyStatus {
  const DailyStatus({required this.streak, required this.claimedToday});

  /// Days of the current 7-day cycle already claimed (0..7).
  final int streak;
  final bool claimedToday;

  /// The streak day today's claim counts as (1..7).
  int get today => claimedToday ? streak : streak % 7 + 1;

  factory DailyStatus.fromJson(Map<String, dynamic> m) => DailyStatus(
    streak: (m['streak'] as num).toInt(),
    claimedToday: m['claimed_today'] as bool,
  );
}

/// One daily mission with today's progress.
class Mission {
  const Mission({
    required this.id,
    required this.goal,
    required this.coins,
    required this.progress,
    required this.claimed,
  });

  final String id;
  final int goal;
  final int coins;
  final int progress;
  final bool claimed;

  bool get ready => !claimed && progress >= goal;

  factory Mission.fromJson(Map<String, dynamic> m) => Mission(
    id: m['id'] as String,
    goal: (m['goal'] as num).toInt(),
    coins: (m['coins'] as num).toInt(),
    progress: (m['progress'] as num).toInt(),
    claimed: m['claimed'] as bool,
  );
}
