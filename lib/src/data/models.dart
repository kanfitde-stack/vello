import 'dart:convert';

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

  /// Translation key for the history row. Daily rewards carry a ref that
  /// says which one (spin, achievement, mission, streak).
  String get labelKey {
    final n = note ?? '';
    if (source == CoinSource.daily) {
      if (n.startsWith('gotd:')) return 'gameOfDay';
      if (n.startsWith('weekly:')) return 'weeklyChallenge';
      if (n.startsWith('spin')) return 'luckySpin';
      if (n.startsWith('ach:')) return 'achievements';
      if (n.startsWith('mission')) return 'missions';
    }
    if (source == CoinSource.adjustment && n.startsWith('promo:')) {
      return 'promoCode';
    }
    if (source == CoinSource.adjustment && n.startsWith('weekprize:')) {
      return 'weeklyPrize';
    }
    return 'src_${source.name}';
  }

  /// Reference worth showing to the player and support (a game session,
  /// offer or request id). Internal markers like "debug" are left out.
  String? get reference {
    final n = note;
    if (n == null || n.isEmpty || n == 'debug' || n == 'admin') return null;
    return n;
  }

  factory LedgerEntry.fromMap(Map<String, dynamic> m) => LedgerEntry(
    amount: m['amount'] as int,
    source: CoinSource.values.byName(m['source'] as String),
    createdAt: DateTime.parse(m['created_at'] as String),
    note: m['ref'] as String?,
  );
}

enum PayoutMethod { paypal, giftCard }

enum WithdrawalStatus { pending, reviewing, approved, paid, rejected }

/// Plain-text receipt of one cash out, for support or the player's records.
/// [t] looks up labels so the receipt is in the app's language.
String withdrawalReceipt(Withdrawal w, String Function(String) t) {
  final d = w.createdAt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final usd = (w.coins / 1000).toStringAsFixed(2);
  final method = w.method == PayoutMethod.giftCard
      ? '${t('giftCard')}${w.brand == null ? '' : ' (${w.brand})'}'
      : 'PayPal';
  return [
    'Vello',
    '${t('rcptId')}: ${w.id}',
    '${t('rcptAmount')}: \$$usd (${w.coins})',
    '${t('rcptMethod')}: $method',
    '${t('rcptTo')}: ${w.destination}',
    '${t('rcptStatus')}: ${t('step_${w.status.name}')}',
    '${t('rcptDate')}: ${d.year}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}',
  ].join('\n');
}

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
/// Offers that take this many days or fewer count as "quick".
const quickOfferDays = 7;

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
    this.badge,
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

  /// 'hot', 'new' or null: a small tag on the offer card.
  final String? badge;

  GameOffer withDone(int done) => GameOffer(
    badge: badge,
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
    this.avatar,
    this.joinedAt,
    this.hideOnBoards = false,
  });

  /// Shown as an anonymous player on leaderboards, with no public card.
  final bool hideOnBoards;

  /// When the account was created (null if unknown).
  final DateTime? joinedAt;

  final String referralCode;
  final String? displayName;
  final String? referredBy;
  final int totalEarned;
  final int gamesPlayed;

  /// Avatar id from [avatars], or null for the default.
  final String? avatar;
}

/// Built-in avatar ids (icons and colours in theme.dart, [avatarStyle]).
const avatarIds = <String>[
  'paw',
  'cat',
  'ghost',
  'alien',
  'robot',
  'crown',
  'rocket',
  'lightning',
];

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

/// What anyone can see about a player from the leaderboard.
class PlayerCard {
  const PlayerCard({
    required this.handle,
    required this.totalEarned,
    required this.games,
    required this.achievements,
    this.avatar,
    this.joinedAt,
    this.isMe = false,
  });
  final String handle;
  final String? avatar;
  final DateTime? joinedAt;
  final int totalEarned;
  final int games;
  final int achievements;
  final bool isMe;

  factory PlayerCard.fromJson(Map<String, dynamic> m) => PlayerCard(
    handle: m['handle'] as String,
    avatar: m['avatar'] as String?,
    joinedAt: m['joined_at'] == null
        ? null
        : DateTime.parse(m['joined_at'] as String),
    totalEarned: (m['total_earned'] as num).toInt(),
    games: (m['games'] as num).toInt(),
    achievements: (m['achievements'] as num).toInt(),
    isMe: m['is_me'] as bool? ?? false,
  );
}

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

/// Result of the daily lucky spin: the wheel slot the server drew.
class SpinResult {
  const SpinResult({required this.slot, required this.coins});
  final int slot;
  final int coins;

  factory SpinResult.fromJson(Map<String, dynamic> m) => SpinResult(
    slot: (m['slot'] as num).toInt(),
    coins: (m['coins'] as num).toInt(),
  );
}

/// Owner dashboard numbers.
class AdminStats {
  const AdminStats({
    this.users = 0,
    this.newToday = 0,
    this.activeToday = 0,
    this.coinsToday = 0,
    this.coinsOutstanding = 0,
    this.pendingCount = 0,
    this.pendingCents = 0,
    this.paidCents = 0,
  });

  final int users;
  final int newToday;
  final int activeToday;
  final int coinsToday;

  /// Coins sitting in all players' balances (what cash outs could cost).
  final int coinsOutstanding;
  final int pendingCount;
  final int pendingCents;
  final int paidCents;

  factory AdminStats.fromJson(Map<String, dynamic> m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return AdminStats(
      users: n('users'),
      newToday: n('new_today'),
      activeToday: n('active_today'),
      coinsToday: n('coins_today'),
      coinsOutstanding: n('coins_outstanding'),
      pendingCount: n('pending_count'),
      pendingCents: n('pending_cents'),
      paidCents: n('paid_cents'),
    );
  }
}

/// A cash out request as the owner sees it, with the facts needed to judge
/// it before paying.
class AdminWithdrawal {
  const AdminWithdrawal({
    required this.id,
    required this.userId,
    required this.handle,
    required this.coins,
    required this.usdCents,
    required this.method,
    required this.destination,
    required this.status,
    required this.createdAt,
    this.brand,
    this.rejectReason,
    this.isBanned = false,
    this.accountDays = 0,
    this.earnedBySource = const {},
    this.paidBefore = 0,
    this.sameDestinationUsers = 0,
  });

  final String id;
  final String userId;
  final String handle;
  final int coins;
  final int usdCents;
  final PayoutMethod method;
  final String destination;
  final WithdrawalStatus status;
  final DateTime createdAt;
  final String? brand;
  final String? rejectReason;
  final bool isBanned;
  final int accountDays;
  final Map<String, int> earnedBySource;
  final int paidBefore;
  final int sameDestinationUsers;

  bool get isFinal =>
      status == WithdrawalStatus.paid || status == WithdrawalStatus.rejected;

  /// Warning signs, as translation keys.
  List<String> get flags => [
    if (sameDestinationUsers > 0) 'shared_destination',
    if (accountDays < 7) 'new_account',
    if (isBanned) 'banned',
  ];

  factory AdminWithdrawal.fromJson(Map<String, dynamic> m) => AdminWithdrawal(
    id: m['id'] as String,
    userId: m['user_id'] as String,
    handle: m['handle'] as String,
    coins: (m['coins'] as num).toInt(),
    usdCents: (m['usd_cents'] as num).toInt(),
    method: m['method'] == 'gift_card'
        ? PayoutMethod.giftCard
        : PayoutMethod.paypal,
    destination: m['destination'] as String,
    status: WithdrawalStatus.values.byName(m['status'] as String),
    createdAt: DateTime.parse(m['created_at'] as String),
    brand: m['reward_brand'] as String?,
    rejectReason: m['reject_reason'] as String?,
    isBanned: m['is_banned'] as bool? ?? false,
    accountDays: (m['account_days'] as num?)?.toInt() ?? 0,
    earnedBySource: {
      for (final e in ((m['earned_by_source'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    },
    paidBefore: (m['paid_before'] as num?)?.toInt() ?? 0,
    sameDestinationUsers: (m['same_destination_users'] as num?)?.toInt() ?? 0,
  );
}

/// Coins earned per day for the 7 days ending [today] (oldest first).
/// Earnings only: cash outs and adjustments are left out.
List<int> earningsByDay(List<LedgerEntry> entries, DateTime today) {
  final end = DateTime(today.year, today.month, today.day);
  final days = List<int>.filled(7, 0);
  for (final e in entries) {
    if (e.amount <= 0 ||
        e.source == CoinSource.withdrawal ||
        e.source == CoinSource.adjustment) {
      continue;
    }
    final d = DateTime(e.createdAt.year, e.createdAt.month, e.createdAt.day);
    final ago = end.difference(d).inDays;
    if (ago >= 0 && ago < 7) days[6 - ago] += e.amount;
  }
  return days;
}

/// One-time achievement with progress.
class Achievement {
  const Achievement({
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

  bool get unlocked => progress >= goal;
  bool get ready => !claimed && unlocked;

  factory Achievement.fromJson(Map<String, dynamic> m) => Achievement(
    id: m['id'] as String,
    goal: (m['goal'] as num).toInt(),
    coins: (m['coins'] as num).toInt(),
    progress: (m['progress'] as num).toInt(),
    claimed: m['claimed'] as bool,
  );
}

/// Compares dotted versions ("0.10.0" > "0.9.9").
bool isOlderVersion(String a, String b) {
  List<int> parts(String v) =>
      v.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final xi = i < x.length ? x[i] : 0, yi = i < y.length ? y[i] : 0;
    if (xi != yi) return xi < yi;
  }
  return false;
}

/// A message for the player: a broadcast from the owner (title/body) or an
/// event the app words itself from [kind] and [data].
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.createdAt,
    this.title,
    this.body,
    this.data = const {},
    this.unread = false,
  });

  final String id;
  final String kind;
  final String? title;
  final String? body;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final bool unread;

  factory AppNotification.fromJson(Map<String, dynamic> m) => AppNotification(
    id: '${m['id']}',
    kind: m['kind'] as String,
    title: m['title'] as String?,
    body: m['body'] as String?,
    data: Map<String, dynamic>.from((m['data'] as Map?) ?? const {}),
    createdAt: DateTime.parse(m['created_at'] as String),
    unread: m['unread'] as bool? ?? false,
  );
}

class NotificationFeed {
  const NotificationFeed({this.unread = 0, this.items = const []});
  final int unread;
  final List<AppNotification> items;
}

class PromoCode {
  const PromoCode({
    required this.code,
    required this.coins,
    required this.maxUses,
    required this.uses,
    this.expiresAt,
  });
  final String code;
  final int coins;
  final int maxUses;
  final int uses;
  final DateTime? expiresAt;

  factory PromoCode.fromJson(Map<String, dynamic> m) => PromoCode(
    code: m['code'] as String,
    coins: (m['coins'] as num).toInt(),
    maxUses: (m['max_uses'] as num).toInt(),
    uses: (m['uses'] as num).toInt(),
    expiresAt: m['expires_at'] == null
        ? null
        : DateTime.parse(m['expires_at'] as String),
  );
}

/// A player as the owner sees them in search results and the detail view.
class AdminPlayer {
  const AdminPlayer({
    required this.userId,
    required this.handle,
    this.email,
    this.isBanned = false,
    this.accountDays = 0,
    this.balance = 0,
    this.games = 0,
    this.ledger = const [],
    this.todayCoins = 0,
    this.note,
  });
  final String userId;

  /// Owner's private note on this player.
  final String? note;

  /// Coins earned today (top earners list only).
  final int todayCoins;

  /// Unusually high for one day: worth a look before paying out.
  bool get flagged => todayCoins >= 1500;
  final String handle;
  final String? email;
  final bool isBanned;
  final int accountDays;
  final int balance;
  final int games;
  final List<LedgerEntry> ledger;

  factory AdminPlayer.fromJson(Map<String, dynamic> m) => AdminPlayer(
    userId: m['user_id'] as String,
    handle: m['handle'] as String,
    email: m['email'] as String?,
    isBanned: m['is_banned'] as bool? ?? false,
    accountDays: (m['account_days'] as num?)?.toInt() ?? 0,
    balance: (m['balance'] as num?)?.toInt() ?? 0,
    games: (m['games'] as num?)?.toInt() ?? 0,
    todayCoins: (m['today_coins'] as num?)?.toInt() ?? 0,
    note: m['note'] as String?,
    ledger: [
      for (final r in (m['ledger'] as List?) ?? const [])
        LedgerEntry.fromMap(Map<String, dynamic>.from(r as Map)),
    ],
  );
}

/// A friend who joined with the player's code.
class Invite {
  const Invite({
    required this.handle,
    required this.joined,
    required this.progress,
    required this.rewarded,
    this.avatar,
  });
  final String handle;
  final DateTime joined;

  /// Coins earned toward the 1,000 that unlock the bonus.
  final int progress;
  final bool rewarded;
  final String? avatar;

  factory Invite.fromJson(Map<String, dynamic> m) => Invite(
    handle: m['handle'] as String,
    joined: DateTime.parse(m['joined'] as String),
    progress: (m['progress'] as num).toInt(),
    rewarded: m['rewarded'] as bool,
    avatar: m['avatar'] as String?,
  );
}

/// A message from a player to the owner.
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.userId,
    required this.handle,
    required this.topic,
    required this.message,
    required this.createdAt,
    this.email,
    this.reply,
  });
  final String id;
  final String userId;
  final String handle;
  final String topic;
  final String message;
  final DateTime createdAt;
  final String? email;
  final String? reply;

  static const topics = ['cashout', 'coins', 'bug', 'idea', 'other'];

  factory SupportTicket.fromJson(Map<String, dynamic> m) => SupportTicket(
    id: '${m['id']}',
    userId: m['user_id'] as String,
    handle: m['handle'] as String,
    topic: m['topic'] as String,
    message: m['message'] as String,
    createdAt: DateTime.parse(m['created_at'] as String),
    email: m['email'] as String?,
    reply: m['reply'] as String?,
  );
}

/// End of the double-coins boost from server config, or null when off.
DateTime? boostUntil(Map<String, String> config) {
  final v = config['boost_until'] ?? '';
  if (v.isEmpty) return null;
  return DateTime.tryParse(v.replaceFirst(' ', 'T'));
}

bool boostActive(Map<String, String> config, DateTime now) {
  final until = boostUntil(config);
  return until != null && until.isAfter(now);
}

/// Same order and start date as the server's _game_of_day().
/// Days shown in the profile's activity calendar (5 weeks).
const activityDays = 35;

/// UTC date key used by the activity calendar, e.g. 2026-12-11.
String utcDayKey(DateTime t) {
  final u = t.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${u.year}-${two(u.month)}-${two(u.day)}';
}

/// Shade of a calendar day: 0 = nothing earned, 4 = a big day.
int activityLevel(int coins) => switch (coins) {
  <= 0 => 0,
  < 50 => 1,
  < 150 => 2,
  < 400 => 3,
  _ => 4,
};

/// Mail domains most players use; a near miss is most likely a typo.
const commonMailDomains = [
  'gmail.com',
  'hotmail.com',
  'outlook.com',
  'yahoo.com',
  'icloud.com',
  'live.com',
];

int _editDistance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// The address with its domain fixed when it is one or two letters away
/// from a common one (gmial.com -> gmail.com), else null. Payouts sent to
/// a mistyped address are lost, so the cash out screen offers this fix.
String? suggestEmailFix(String email) {
  final e = email.trim().toLowerCase();
  final at = e.lastIndexOf('@');
  if (at <= 0 || at == e.length - 1) return null;
  final domain = e.substring(at + 1);
  if (commonMailDomains.contains(domain)) return null;
  String? best;
  var bestD = 3;
  for (final d in commonMailDomains) {
    final dist = _editDistance(domain, d);
    if (dist < bestD) {
      bestD = dist;
      best = d;
    }
  }
  return best == null ? null : '${email.trim().substring(0, at)}@$best';
}

/// Days until [left] more coins at the player's pace: the average of the
/// last 7 UTC days (today included) in [daily], keyed by [utcDayKey].
/// Null when nothing was earned that week, so there is no pace yet.
int? daysToGoal(int left, Map<String, int> daily, DateTime now) {
  if (left <= 0) return 0;
  final u = now.toUtc();
  final today = DateTime.utc(u.year, u.month, u.day);
  var week = 0;
  for (var i = 0; i < 7; i++) {
    week += daily[utcDayKey(today.subtract(Duration(days: i)))] ?? 0;
  }
  if (week <= 0) return null;
  return (left * 7 / week).ceil();
}

const gameOfDayOrder = [
  'tap_rush',
  'memory',
  'color_match',
  'coin_catch',
  'stack',
  'quick_math',
  'reaction',
  'pattern',
];

/// Today's featured game (UTC day, like the server). Its first real round
/// each day pays [gameOfDayBonus] extra coins.
String gameOfDay(DateTime now) {
  final u = now.toUtc();
  final days = DateTime.utc(
    u.year,
    u.month,
    u.day,
  ).difference(DateTime.utc(2026, 1, 1)).inDays;
  return gameOfDayOrder[days % gameOfDayOrder.length];
}

const gameOfDayBonus = 10;

/// Change from last week to this week in percent, or null when last week
/// had nothing to compare with.
int? weekChangePercent(int thisWeek, int lastWeek) =>
    lastWeek <= 0 ? null : ((thisWeek - lastWeek) * 100 / lastWeek).round();

/// Everything the app knows about the player, as readable JSON they can
/// copy (Settings > Security > Copy my data).
String myDataJson(
  Profile p,
  List<LedgerEntry> history,
  List<Withdrawal> withdrawals,
  DateTime now,
) => const JsonEncoder.withIndent('  ').convert({
  'exported_at': now.toUtc().toIso8601String(),
  'profile': {
    'name': p.displayName,
    'avatar': p.avatar,
    'invite_code': p.referralCode,
    'invited_by': p.referredBy,
    'joined_at': p.joinedAt?.toUtc().toIso8601String(),
    'total_earned': p.totalEarned,
    'rounds_played': p.gamesPlayed,
  },
  'coins': [
    for (final e in history)
      {
        'amount': e.amount,
        'source': e.source.name,
        'at': e.createdAt.toUtc().toIso8601String(),
      },
  ],
  'cash_outs': [
    for (final w in withdrawals)
      {
        'id': w.id,
        'coins': w.coins,
        'method': w.method.name,
        'brand': w.brand,
        'sent_to': w.destination,
        'status': w.status.name,
        'reason': w.rejectReason,
        'at': w.createdAt.toUtc().toIso8601String(),
      },
  ],
});

/// Hours left to keep the daily streak, when it is at risk: the player has
/// a streak, hasn't claimed today, and the day ends within [window] hours.
/// The day ends at midnight UTC like the server (local midnight in demo).
int? streakHoursLeft(
  DailyStatus st,
  DateTime now, {
  bool localDay = false,
  int window = 6,
}) {
  if (st.claimedToday || st.streak <= 0) return null;
  final n = localDay ? now : now.toUtc();
  final end = localDay
      ? DateTime(n.year, n.month, n.day + 1)
      : DateTime.utc(n.year, n.month, n.day + 1);
  final left = end.difference(n);
  if (left > Duration(hours: window)) return null;
  return left.inMinutes ~/ 60 + 1;
}

/// Turns the server's breakdown rows into coins per source, biggest first.
List<(CoinSource, int)> parseBreakdown(List<dynamic> rows) {
  final out = <(CoinSource, int)>[];
  for (final r in rows) {
    final m = Map<String, dynamic>.from(r as Map);
    final src = CoinSource.values
        .where((c) => c.name == m['source'])
        .firstOrNull;
    final coins = (m['coins'] as num).toInt();
    if (src != null && coins > 0) out.add((src, coins));
  }
  out.sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

/// A recently paid cash out, as other players see it: masked name only.
class RecentPayout {
  const RecentPayout({
    required this.name,
    required this.usdCents,
    required this.method,
    required this.paidAt,
    this.avatar,
    this.brand,
  });
  final String name;
  final String? avatar;
  final int usdCents;
  final PayoutMethod method;
  final String? brand;
  final DateTime paidAt;

  factory RecentPayout.fromJson(Map<String, dynamic> m) => RecentPayout(
    name: m['name'] as String,
    avatar: m['avatar'] as String?,
    usdCents: (m['usd_cents'] as num).toInt(),
    method: m['method'] == 'gift_card'
        ? PayoutMethod.giftCard
        : PayoutMethod.paypal,
    brand: m['reward_brand'] as String?,
    paidAt: DateTime.parse(m['paid_at'] as String),
  );
}

/// Cents a player has actually received (paid cash outs only).
int paidOutCents(List<Withdrawal> ws) => ws
    .where((w) => w.status == WithdrawalStatus.paid)
    .fold(0, (sum, w) => sum + w.coins ~/ 10);

/// Coins from games since midnight UTC, the day the server's daily game
/// cap counts in.
/// Coins earned (not cash outs or corrections) on the local calendar day
/// before [now].
int coinsYesterday(List<LedgerEntry> history, DateTime now) {
  final l = now.toLocal();
  final end = DateTime(l.year, l.month, l.day);
  final start = DateTime(l.year, l.month, l.day - 1);
  return history
      .where(
        (e) =>
            e.amount > 0 &&
            e.source != CoinSource.withdrawal &&
            e.source != CoinSource.adjustment &&
            !e.createdAt.toLocal().isBefore(start) &&
            e.createdAt.toLocal().isBefore(end),
      )
      .fold(0, (sum, e) => sum + e.amount);
}

/// Text a player sends a friend after a round: score, game and invite code.
String challengeText({
  required String template,
  required String game,
  required int score,
  required String code,
}) => template
    .replaceAll('{game}', game)
    .replaceAll('{score}', '$score')
    .replaceAll('{code}', code);

int gameCoinsToday(List<LedgerEntry> history, DateTime now) {
  final u = now.toUtc();
  final start = DateTime.utc(u.year, u.month, u.day);
  return history
      .where(
        (e) =>
            e.source == CoinSource.game &&
            e.amount > 0 &&
            !e.createdAt.toUtc().isBefore(start),
      )
      .fold(0, (sum, e) => sum + e.amount);
}

/// One game in the player's stats.
class GameStat {
  const GameStat({
    required this.game,
    required this.rounds,
    required this.best,
    required this.coins,
  });
  final String game;
  final int rounds;
  final int best;
  final int coins;

  factory GameStat.fromJson(Map<String, dynamic> m) => GameStat(
    game: m['game'] as String,
    rounds: (m['rounds'] as num).toInt(),
    best: (m['best'] as num).toInt(),
    coins: (m['coins'] as num).toInt(),
  );
}

/// One day in the owner's chart.
class DailyPoint {
  const DailyPoint({
    required this.day,
    required this.coinsIn,
    required this.requestedCents,
    required this.newUsers,
  });
  final DateTime day;
  final int coinsIn;
  final int requestedCents;
  final int newUsers;

  factory DailyPoint.fromJson(Map<String, dynamic> m) => DailyPoint(
    day: DateTime.parse(m['day'] as String),
    coinsIn: (m['coins_in'] as num).toInt(),
    requestedCents: (m['requested_cents'] as num).toInt(),
    newUsers: (m['new_users'] as num).toInt(),
  );
}

/// Open cash out requests as tab-separated text (pastes into a sheet).
String withdrawalsTsv(List<AdminWithdrawal> list) {
  final b = StringBuffer(
    'date\tplayer\tusd\tmethod\tbrand\tdestination\tstatus\n',
  );
  for (final w in list) {
    String clean(String v) => v.replaceAll(RegExp(r'[\t\n\r]'), ' ');
    b.writeln(
      [
        w.createdAt.toUtc().toIso8601String().substring(0, 10),
        clean(w.handle),
        (w.usdCents / 100).toStringAsFixed(2),
        w.method.name,
        clean(w.brand ?? ''),
        clean(w.destination),
        w.status.name,
      ].join('\t'),
    );
  }
  return b.toString();
}

/// Play [goal] real rounds this week (Monday to Sunday, UTC) for [reward].
class WeeklyChallenge {
  const WeeklyChallenge({
    required this.goal,
    required this.reward,
    required this.rounds,
    required this.claimed,
    required this.endsAt,
  });
  final int goal;
  final int reward;
  final int rounds;
  final bool claimed;
  final DateTime endsAt;

  bool get ready => !claimed && rounds >= goal;

  factory WeeklyChallenge.fromJson(Map<String, dynamic> m) => WeeklyChallenge(
    goal: (m['goal'] as num).toInt(),
    reward: (m['reward'] as num).toInt(),
    rounds: (m['rounds'] as num).toInt(),
    claimed: m['claimed'] as bool,
    endsAt: DateTime.parse(m['ends_at'] as String),
  );
}

/// Monday 00:00 UTC of the week holding [now].
/// Time left until the weekly board starts over (Monday 00:00 UTC).
Duration weekResetIn(DateTime now) =>
    weekStartUtc(now).add(const Duration(days: 7)).difference(now.toUtc());

/// "2d 5h" / "5h 12m" style text for [d], using [t] for the unit labels.
String shortDuration(Duration d, String Function(String) t) {
  if (d.isNegative) d = Duration.zero;
  final days = d.inDays, hours = d.inHours % 24, mins = d.inMinutes % 60;
  if (days > 0) return '$days${t('unitD')} $hours${t('unitH')}';
  return '$hours${t('unitH')} $mins${t('unitM')}';
}

DateTime weekStartUtc(DateTime now) {
  final u = now.toUtc();
  final day = DateTime.utc(u.year, u.month, u.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// Days until [balance] reaches [target] at the average pace of [lastWeek]
/// (coins per day). 0 when already there, null with no recent earnings.
int? daysToCashout({
  required int balance,
  required List<int> lastWeek,
  required int target,
}) {
  if (balance >= target) return 0;
  final perDay = lastWeek.fold(0, (a, b) => a + b) / lastWeek.length;
  if (perDay <= 0) return null;
  return ((target - balance) / perDay).ceil();
}

/// One line of the owner's activity log.
class AdminAction {
  const AdminAction({
    required this.action,
    required this.target,
    required this.detail,
    required this.createdAt,
    required this.admin,
  });
  final String action;
  final String target;
  final Map<String, dynamic> detail;
  final DateTime createdAt;
  final String admin;

  factory AdminAction.fromJson(Map<String, dynamic> m) => AdminAction(
    action: m['action'] as String,
    target: (m['target'] as String?) ?? '',
    detail: Map<String, dynamic>.from((m['detail'] as Map?) ?? const {}),
    createdAt: DateTime.parse(m['created_at'] as String),
    admin: (m['admin'] as String?) ?? 'owner',
  );

  /// Short readable detail, e.g. "amount: 50, reason: bug".
  String get summary => detail.entries
      .where((e) => '${e.value}'.isNotEmpty)
      .map((e) => '${e.key}: ${e.value}')
      .join(', ');
}

/// Reject reason the server stores when the player cancels a request.
const cancelledByPlayer = 'cancelled_by_player';
