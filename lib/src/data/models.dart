enum CoinSource { game, survey, offer, ad, daily, referral, withdrawal, adjustment }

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
const rewardAmountsUsd = <int>[1, 5, 10, 25];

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
