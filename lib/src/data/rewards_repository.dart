import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'economy.dart';
import 'models.dart';

class RewardsException implements Exception {
  RewardsException(this.code);
  final String code;
  @override
  String toString() => 'RewardsException($code)';
}

/// All coin changes happen on the server. The app only asks.
abstract class RewardsRepository {
  Future<int> balance();
  Future<List<LedgerEntry>> history();
  Future<List<Withdrawal>> withdrawals();

  /// Returns a server game-session id. Required before [finishGame].
  Future<String> startGame(String game);

  /// Returns coins awarded (server decides, after its own checks).
  Future<int> finishGame(String sessionId, int score);

  /// Returns coins awarded, or 0 if already claimed today. The amount grows
  /// with the streak ([Economy.dailyStreakCoins]).
  Future<int> claimDailyBonus();

  Future<DailyStatus> dailyStatus();

  /// Today's missions with progress.
  Future<List<Mission>> missions();

  /// Claims a finished mission. Returns coins (0 if not ready or taken).
  Future<int> claimMission(String id);

  Future<Withdrawal> requestWithdrawal({
    required int coins,
    required PayoutMethod method,
    required String destination,
    String? brand,
  });

  /// Cancels a still-pending cash out; returns the coins given back.
  Future<int> cancelWithdrawal(String id);

  Future<List<EarnTask>> earnTasks();

  /// "Play a real game" offers with step-by-step rewards.
  Future<List<GameOffer>> gameOffers();

  /// Permanently deletes the account and all its coins (store rules require
  /// in-app account deletion).
  Future<void> deleteAccount();

  /// Top 50 players by coins earned this week (Monday to now), plus the
  /// signed-in player's own row if they are outside the top 50.
  Future<List<LeaderRow>> weeklyLeaderboard();

  /// Coins earned ever, top 50 plus me.
  Future<List<LeaderRow>> allTimeLeaderboard();

  /// The last paid cash outs of all players (masked names), newest first.
  Future<List<RecentPayout>> recentPayouts();

  /// This week's board among friends: you, who you invited, who invited you.
  Future<List<LeaderRow>> friendsLeaderboard();

  /// Coins earned per source in the last 30 days, biggest first.
  Future<List<(CoinSource, int)>> earningsBreakdown();

  /// Coins earned this week (from Monday UTC) and the week before.
  Future<(int, int)> weekCompare();

  /// Coins earned this calendar month (UTC) and the month before.
  Future<(int, int)> monthCompare();

  /// Coins earned per UTC day over the last [activityDays] days, keyed by
  /// [utcDayKey]. Cash outs and adjustments excluded; empty days left out.
  Future<Map<String, int>> dailyCoins();

  /// Public card of a player on the board, or null if not found.
  Future<PlayerCard?> playerCard(String handle);

  Future<Profile> profile();

  /// Links this account to a friend's invite code (once). Both get a bonus
  /// when this account has earned its first 1,000 coins.
  Future<void> applyReferralCode(String code);

  /// Id passed to the ad network so the server can credit the right user.
  String get userId;

  /// Rewarded ads the user can still watch today.
  Future<int> adsLeftToday();

  /// Called after an ad was watched. Demo credits coins directly; the real
  /// backend is credited by the ad network's server callback, so this only
  /// waits briefly for it.
  Future<void> afterAdWatched();

  /// One-time achievements with progress.
  Future<List<Achievement>> achievements();

  /// Claims an unlocked achievement. Returns coins (0 if not ready or taken).
  Future<int> claimAchievement(String id);

  /// Best score per game id, from rounds that ran their course.
  Future<Map<String, int>> bestScores();

  /// Rounds, best score and coins per game, most played first.
  Future<List<GameStat>> gameStats();

  Future<WeeklyChallenge> weeklyChallenge();

  /// Pays the weekly reward once; throws `not_ready` or `already_claimed`.
  Future<int> claimWeeklyChallenge();

  /// Owner only: last [days] days, oldest first.
  Future<List<DailyPoint>> adminDaily({int days = 7});

  /// True when today's free lucky spin has not been used.
  Future<bool> spinAvailable();

  /// Spins the wheel once (per day). The server draws the slot and credits
  /// the coins; throws `already_spun` if used today.
  Future<SpinResult> spinWheel();

  /// Messages for the player (owner broadcasts and account events).
  Future<NotificationFeed> notifications();
  Future<void> markNotificationsRead();

  /// Redeems a promo code. Returns the coins added.
  Future<int> redeemPromo(String code);

  /// One more spin today after watching an ad (after the free spin).
  Future<bool> extraSpinAvailable();
  Future<SpinResult> spinWheelExtra();

  /// Server settings such as min_version and latest_version.
  Future<Map<String, String>> appConfig();

  /// Changes the display name and/or avatar (null keeps the current one).
  Future<void> updateProfile({String? name, String? avatar});

  /// Stay on leaderboards anonymously (no name, no public card).
  Future<void> setBoardPrivacy(bool hide);

  /// Friends who joined with this player's code.
  Future<List<Invite>> invites();

  /// Sends a message to the owner (topic from [SupportTicket.topics]).
  Future<void> submitTicket(String topic, String message);

  // ---------------------------------------------------------- owner tools
  /// True for accounts listed in the server's `admins` table.
  Future<bool> isAdmin();

  Future<AdminStats> adminStats();

  /// Cash out requests. [status] is 'open' (pending, reviewing, approved),
  /// 'all', or one status name.
  Future<List<AdminWithdrawal>> adminWithdrawals({String status = 'open'});

  /// Moves a request to reviewing, approved, paid or rejected. Rejecting
  /// needs a [reason] and refunds the coins. Paid and rejected are final.
  Future<void> adminUpdateWithdrawal(
    String id,
    WithdrawalStatus status, {
    String? reason,
  });

  Future<void> adminSetBanned(String userId, bool banned, {String? reason});

  Future<void> adminBroadcast(String title, String body);
  Future<void> adminCreatePromo(
    String code,
    int coins, {
    required int maxUses,
    int? days,
  });
  Future<List<PromoCode>> adminPromos();
  Future<List<AdminPlayer>> adminFindPlayers(String query);

  /// The 10 players who earned the most today.
  Future<List<AdminPlayer>> adminTopEarners();
  Future<AdminPlayer> adminPlayer(String userId);
  Future<void> adminAdjustCoins(String userId, int amount, String reason);

  /// Saves the owner's private note on a player (empty clears it).
  Future<void> adminSetNote(String userId, String note);
  Future<void> adminSetConfig(String key, String value);
  Future<List<SupportTicket>> adminTickets();

  /// Closes a ticket; a non-empty [reply] reaches the player as a message.
  Future<void> adminCloseTicket(String id, {String? reply});

  /// Notice on every player's home; empty hides it.
  Future<void> adminSetNotice(String text);

  /// Owner actions, newest first (last 100).
  Future<List<AdminAction>> adminActivity();

  /// Double coins from games for [hours] (1-24). Returns the end time.
  Future<DateTime> adminStartBoost(int hours);
  Future<void> adminStopBoost();
}

/// In-memory backend so the app runs with no server (development, tests,
/// store screenshots). Mirrors the server rules in a simplified way.
class DemoRewardsRepository implements RewardsRepository {
  DemoRewardsRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  late final DateTime _joined = _clock();
  final List<LedgerEntry> _ledger = [];
  final List<Withdrawal> _withdrawals = [];
  final Map<String, DateTime> _sessions = {};
  DateTime? _lastDaily;
  int _streak = 0;
  final List<DateTime> _gameDates = [];
  final Set<String> _missionsClaimed = {};
  int _ids = 0;

  int get _balance => _ledger.fold(0, (s, e) => s + e.amount);

  int _gameCoinsToday() {
    final now = _clock();
    return _ledger
        .where(
          (e) =>
              e.source == CoinSource.game &&
              e.createdAt.year == now.year &&
              e.createdAt.month == now.month &&
              e.createdAt.day == now.day,
        )
        .fold(0, (s, e) => s + e.amount);
  }

  void _add(int amount, CoinSource source, [String? note]) => _ledger.insert(
    0,
    LedgerEntry(
      amount: amount,
      source: source,
      createdAt: _clock(),
      note: note,
    ),
  );

  @override
  Future<int> balance() async => _balance;

  @override
  Future<List<LedgerEntry>> history() async => List.unmodifiable(_ledger);

  @override
  Future<List<Withdrawal>> withdrawals() async =>
      List.unmodifiable(_withdrawals);

  @override
  Future<String> startGame(String game) async {
    final id = 'demo-${_ids++}';
    _sessions[id] = _clock();
    _sessionGames[id] = game;
    return id;
  }

  @override
  Future<int> finishGame(String sessionId, int score) async {
    if (_sessions.remove(sessionId) == null) {
      throw RewardsException('invalid_session');
    }
    _gamesPlayed++;
    _gameDates.add(_clock());
    final game = _sessionGames.remove(sessionId) ?? '';
    if (score > (_best[game] ?? -1)) _best[game] = score;
    final left = Economy.dailyGameCap - _gameCoinsToday();
    var coins = Economy.coinsForScore(score);
    if (boostActive(_config, _clock())) coins *= 2;
    if (coins > left) coins = left < 0 ? 0 : left;
    if (coins > 0) _add(coins, CoinSource.game);
    if (score > 0) _realRounds.add(_clock());
    final st =
        _stats[game] ?? const GameStat(game: '', rounds: 0, best: 0, coins: 0);
    _stats[game] = GameStat(
      game: game,
      rounds: st.rounds + 1,
      best: score > st.best ? score : st.best,
      coins: st.coins + coins,
    );
    final now = _clock();
    if (gameOfDayOn && score > 0 && game == gameOfDay(now)) {
      final ref = 'gotd:${now.toUtc().toIso8601String().substring(0, 10)}';
      if (!_ledger.any((e) => e.note == ref)) {
        _add(gameOfDayBonus, CoinSource.daily, ref);
        coins += gameOfDayBonus;
      }
    }
    return coins;
  }

  final Map<String, GameStat> _stats = {};
  final List<DateTime> _realRounds = [];

  int _roundsThisWeek() {
    final start = weekStartUtc(_clock());
    return _realRounds.where((t) => !t.toUtc().isBefore(start)).length;
  }

  String _weekRef() {
    final start = weekStartUtc(_clock());
    return 'weekly:${start.toIso8601String().substring(0, 10)}';
  }

  @override
  Future<WeeklyChallenge> weeklyChallenge() async => WeeklyChallenge(
    goal: 30,
    reward: 100,
    rounds: _roundsThisWeek(),
    claimed: _ledger.any((e) => e.note == _weekRef()),
    endsAt: weekStartUtc(_clock()).add(const Duration(days: 7)),
  );

  @override
  Future<int> claimWeeklyChallenge() async {
    final c = await weeklyChallenge();
    if (c.claimed) throw RewardsException('already_claimed');
    if (c.rounds < c.goal) throw RewardsException('not_ready');
    _add(c.reward, CoinSource.daily, _weekRef());
    return c.reward;
  }

  /// Off in widget tests so round payouts don't depend on the date.
  bool gameOfDayOn = true;

  @override
  Future<List<GameStat>> gameStats() async =>
      _stats.values.toList()..sort((a, b) => b.rounds.compareTo(a.rounds));

  @override
  Future<List<DailyPoint>> adminDaily({int days = 7}) async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final d = today.subtract(Duration(days: i));
          final e = d.add(const Duration(days: 1));
          bool inDay(DateTime t) => !t.isBefore(d) && t.isBefore(e);
          return DailyPoint(
            day: d,
            coinsIn: _ledger
                .where(
                  (x) =>
                      inDay(x.createdAt) &&
                      x.amount > 0 &&
                      x.source != CoinSource.withdrawal &&
                      x.source != CoinSource.adjustment,
                )
                .fold(0, (a, x) => a + x.amount),
            requestedCents: _withdrawals
                .where((w) => inDay(w.createdAt))
                .fold(0, (a, w) => a + w.coins ~/ 10),
            newUsers: i == 0 ? 1 : 0,
          );
        }(),
    ];
  }

  @override
  Future<int> claimDailyBonus() async {
    final now = _clock();
    final last = _lastDaily;
    if (last != null && _sameDay(last, now)) return 0;
    final yesterday = now.subtract(const Duration(days: 1));
    _streak = last != null && _sameDay(last, yesterday) ? _streak % 7 + 1 : 1;
    _lastDaily = now;
    final coins = Economy.dailyCoinsForDay(_streak);
    _add(coins, CoinSource.daily);
    return coins;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String get _todayKey {
    final n = _clock();
    return '${n.year}-${n.month}-${n.day}';
  }

  @override
  Future<DailyStatus> dailyStatus() async {
    final now = _clock();
    final last = _lastDaily;
    if (last != null && _sameDay(last, now)) {
      return DailyStatus(streak: _streak, claimedToday: true);
    }
    final alive =
        last != null && _sameDay(last, now.subtract(const Duration(days: 1)));
    return DailyStatus(streak: alive ? _streak % 7 : 0, claimedToday: false);
  }

  @override
  Future<List<Mission>> missions() async {
    final now = _clock();
    final today = _ledger.where((e) => _sameDay(e.createdAt, now));
    int progress(String id) => switch (id) {
      'play_3' => _gameDates.where((d) => _sameDay(d, now)).length,
      'ads_2' => today.where((e) => e.source == CoinSource.ad).length,
      _ =>
        today
            .where(
              (e) =>
                  e.amount > 0 &&
                  e.source != CoinSource.daily &&
                  e.source != CoinSource.adjustment,
            )
            .fold(0, (a, e) => a + e.amount),
    };
    return [
      for (final (id, goal, coins) in Economy.missions)
        Mission(
          id: id,
          goal: goal,
          coins: coins,
          progress: progress(id),
          claimed: _missionsClaimed.contains('$id:$_todayKey'),
        ),
    ];
  }

  @override
  Future<int> claimMission(String id) async {
    final m = (await missions()).where((m) => m.id == id).firstOrNull;
    if (m == null || !m.ready) return 0;
    _missionsClaimed.add('$id:$_todayKey');
    _add(m.coins, CoinSource.daily, 'mission:$id');
    final all = Economy.missions.every(
      (x) => _missionsClaimed.contains('${x.$1}:$_todayKey'),
    );
    if (all && _missionsClaimed.add('all:$_todayKey')) {
      _add(Economy.allMissionsBonus, CoinSource.daily, 'missions_all');
      return m.coins + Economy.allMissionsBonus;
    }
    return m.coins;
  }

  @override
  Future<Withdrawal> requestWithdrawal({
    required int coins,
    required PayoutMethod method,
    required String destination,
    String? brand,
  }) async {
    if (coins < Economy.minWithdrawCoins) {
      throw RewardsException('below_minimum');
    }
    if (destination.trim().isEmpty) throw RewardsException('bad_destination');
    final open = _withdrawals.where(
      (w) =>
          w.status == WithdrawalStatus.pending ||
          w.status == WithdrawalStatus.reviewing ||
          w.status == WithdrawalStatus.approved,
    );
    if (open.length >= 3) throw RewardsException('too_many_requests');
    if (coins > _balance) throw RewardsException('insufficient_balance');
    final w = Withdrawal(
      id: 'w-${_ids++}',
      coins: coins,
      method: method,
      destination: destination.trim(),
      status: WithdrawalStatus.pending,
      createdAt: _clock(),
      brand: brand,
    );
    _withdrawals.insert(0, w);
    _add(-coins, CoinSource.withdrawal, w.id);
    return w;
  }

  @override
  Future<int> cancelWithdrawal(String id) async {
    final i = _withdrawals.indexWhere((w) => w.id == id);
    if (i < 0) throw RewardsException('not_found');
    final w = _withdrawals[i];
    if (w.status != WithdrawalStatus.pending) {
      throw RewardsException('already_final');
    }
    _withdrawals[i] = Withdrawal(
      id: w.id,
      coins: w.coins,
      method: w.method,
      destination: w.destination,
      status: WithdrawalStatus.rejected,
      createdAt: w.createdAt,
      brand: w.brand,
      rejectReason: cancelledByPlayer,
    );
    _add(w.coins, CoinSource.adjustment, 'refund:${w.id}');
    return w.coins;
  }

  String? _referredBy;
  int _gamesPlayed = 0;

  @override
  String get userId => 'demo-user';

  int _adsToday() {
    final now = _clock();
    return _ledger
        .where(
          (e) =>
              e.source == CoinSource.ad &&
              e.createdAt.year == now.year &&
              e.createdAt.month == now.month &&
              e.createdAt.day == now.day,
        )
        .length;
  }

  @override
  Future<int> adsLeftToday() async => Economy.adsPerDay - _adsToday();

  @override
  Future<void> afterAdWatched() async {
    if (_adsToday() >= Economy.adsPerDay) {
      throw RewardsException('daily_ad_limit');
    }
    _add(Economy.coinsPerAd, CoinSource.ad);
    if (_lastSpin != null && _sameDay(_lastSpin!, _clock())) _adsAfterSpin++;
  }

  @override
  Future<Profile> profile() async => Profile(
    referralCode: 'VELLO7K2',
    displayName: _name ?? 'Player',
    avatar: _avatar,
    referredBy: _referredBy,
    totalEarned: _ledger
        .where((e) => e.amount > 0 && e.source != CoinSource.adjustment)
        .fold(0, (a, e) => a + e.amount),
    gamesPlayed: _gamesPlayed,
    joinedAt: _joined,
    hideOnBoards: _hideOnBoards,
  );

  bool _hideOnBoards = false;

  @override
  Future<void> setBoardPrivacy(bool hide) async => _hideOnBoards = hide;

  @override
  Future<void> applyReferralCode(String code) async {
    final c = code.trim().toUpperCase();
    if (_referredBy != null) throw RewardsException('already_referred');
    if (c.isEmpty || c == 'VELLO7K2') throw RewardsException('bad_referral');
    _referredBy = c;
  }

  /// Demo only: lets a developer credit coins as if a survey/offer postback
  /// arrived.
  void simulatePostback(EarnTask task) => _add(
    task.coins,
    task.isSurvey ? CoinSource.survey : CoinSource.offer,
    task.id,
  );

  /// Demo only: credit coins as if an offer postback arrived.
  void debugCredit(int coins) => _add(coins, CoinSource.offer, 'debug');

  final _offerProgress = <String, int>{};

  /// Demo only: the game confirmed the next step of [offerId]. Returns the
  /// coins credited (0 when every step is already done).
  int completeNextOfferStep(String offerId) {
    final offer = demoGameOffers.firstWhere((o) => o.id == offerId);
    final done = _offerProgress[offerId] ?? 0;
    if (done >= offer.steps.length) return 0;
    final coins = offer.steps[done].coins;
    _offerProgress[offerId] = done + 1;
    _add(coins, CoinSource.offer, offer.title);
    return coins;
  }

  @override
  Future<List<EarnTask>> earnTasks() async => const [
    EarnTask(
      id: 's1',
      title: 'Shopping habits',
      coins: 150,
      minutes: 8,
      isSurvey: true,
    ),
    EarnTask(
      id: 's2',
      title: 'Mobile games you play',
      coins: 90,
      minutes: 5,
      isSurvey: true,
    ),
    EarnTask(
      id: 's3',
      title: 'Food and delivery apps',
      coins: 220,
      minutes: 12,
      isSurvey: true,
    ),
  ];

  @override
  Future<List<GameOffer>> gameOffers() async => [
    for (final o in demoGameOffers) o.withDone(_offerProgress[o.id] ?? 0),
  ];

  @override
  Future<PlayerCard?> playerCard(String handle) async {
    final row = (await weeklyLeaderboard())
        .where((r) => r.handle.toLowerCase() == handle.toLowerCase())
        .firstOrNull;
    if (row == null) return null;
    return PlayerCard(
      handle: row.handle,
      totalEarned: row.totalEarned,
      games: row.isMe ? _gamesPlayed : row.totalEarned ~/ 90,
      achievements: row.isMe
          ? _ledger.where((e) => (e.note ?? '').startsWith('ach:')).length
          : row.totalEarned ~/ 12000,
      joinedAt: row.isMe ? _joined : DateTime(2026, 10, 3),
      isMe: row.isMe,
    );
  }

  @override
  Future<(int, int)> monthCompare() async {
    final n = _clock().toUtc();
    final mo = DateTime.utc(n.year, n.month);
    final prev = DateTime.utc(n.year, n.month - 1);
    var thisMonth = 0, lastMonth = 0;
    for (final e in _ledger) {
      if (e.amount <= 0 ||
          e.source == CoinSource.withdrawal ||
          e.source == CoinSource.adjustment) {
        continue;
      }
      final t = e.createdAt.toUtc();
      if (!t.isBefore(mo)) {
        thisMonth += e.amount;
      } else if (!t.isBefore(prev)) {
        lastMonth += e.amount;
      }
    }
    return (thisMonth, lastMonth);
  }

  @override
  Future<Map<String, int>> dailyCoins() async {
    final today = _clock().toUtc();
    final from = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).subtract(const Duration(days: activityDays - 1));
    final out = <String, int>{};
    for (final e in _ledger) {
      if (e.amount <= 0 ||
          e.source == CoinSource.withdrawal ||
          e.source == CoinSource.adjustment ||
          e.createdAt.toUtc().isBefore(from)) {
        continue;
      }
      final k = utcDayKey(e.createdAt);
      out[k] = (out[k] ?? 0) + e.amount;
    }
    return out;
  }

  @override
  Future<(int, int)> weekCompare() async {
    final wk = weekStartUtc(_clock());
    final prev = wk.subtract(const Duration(days: 7));
    var thisWeek = 0, lastWeek = 0;
    for (final e in _ledger) {
      if (e.amount <= 0 ||
          e.source == CoinSource.withdrawal ||
          e.source == CoinSource.adjustment) {
        continue;
      }
      final t = e.createdAt.toUtc();
      if (!t.isBefore(wk)) {
        thisWeek += e.amount;
      } else if (!t.isBefore(prev)) {
        lastWeek += e.amount;
      }
    }
    return (thisWeek, lastWeek);
  }

  @override
  Future<List<(CoinSource, int)>> earningsBreakdown() async {
    final from = _clock().subtract(const Duration(days: 30));
    final sums = <String, int>{};
    for (final e in _ledger) {
      if (e.amount <= 0 || e.createdAt.isBefore(from)) continue;
      if (e.source == CoinSource.withdrawal ||
          e.source == CoinSource.adjustment) {
        continue;
      }
      sums[e.source.name] = (sums[e.source.name] ?? 0) + e.amount;
    }
    return parseBreakdown([
      for (final MapEntry(:key, :value) in sums.entries)
        {'source': key, 'coins': value},
    ]);
  }

  @override
  Future<List<RecentPayout>> recentPayouts() async {
    final now = _clock();
    return [
      for (final w in _withdrawals.where(
        (w) => w.status == WithdrawalStatus.paid,
      ))
        RecentPayout(
          name: 'p***',
          usdCents: w.coins ~/ 10,
          method: w.method,
          brand: w.brand,
          paidAt: w.createdAt,
        ),
      RecentPayout(
        name: 'n***',
        avatar: 'cat',
        usdCents: 2500,
        method: PayoutMethod.giftCard,
        brand: 'amazon',
        paidAt: now.subtract(const Duration(hours: 3)),
      ),
      RecentPayout(
        name: 'a***',
        avatar: 'ghost',
        usdCents: 1000,
        method: PayoutMethod.paypal,
        paidAt: now.subtract(const Duration(hours: 9)),
      ),
      RecentPayout(
        name: 'm***',
        usdCents: 5000,
        method: PayoutMethod.giftCard,
        brand: 'google_play',
        paidAt: now.subtract(const Duration(days: 1, hours: 2)),
      ),
    ];
  }

  @override
  Future<List<LeaderRow>> allTimeLeaderboard() async {
    final total = _ledger
        .where((e) => e.amount > 0 && e.source != CoinSource.adjustment)
        .fold(0, (a, e) => a + e.amount);
    final rows = <(String, int, bool)>[
      for (final (h, _, t) in _demoPlayers) (h, t, false),
      if (total > 0) ('player', total, true),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [
      for (final (i, r) in rows.indexed)
        LeaderRow(
          rank: i + 1,
          handle: r.$1,
          coins: r.$2,
          totalEarned: r.$2,
          isMe: r.$3,
        ),
    ];
  }

  @override
  Future<List<LeaderRow>> friendsLeaderboard() async {
    final all = await weeklyLeaderboard();
    final me = all.where((r) => r.isMe).firstOrNull;
    // Demo friends: two players near the bottom of the board.
    final friends = all.where((r) => !r.isMe).toList().reversed.take(2);
    final rows = [?me, ...friends]..sort((a, b) => b.coins.compareTo(a.coins));
    return [
      for (final (i, r) in rows.indexed)
        LeaderRow(
          rank: i + 1,
          handle: r.handle,
          coins: r.coins,
          totalEarned: r.totalEarned,
          isMe: r.isMe,
        ),
    ];
  }

  @override
  Future<List<LeaderRow>> weeklyLeaderboard() async {
    final now = _clock();
    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final mine = _ledger
        .where(
          (e) =>
              e.amount > 0 &&
              e.source != CoinSource.adjustment &&
              !e.createdAt.isBefore(monday),
        )
        .fold(0, (a, e) => a + e.amount);
    final total = _ledger
        .where((e) => e.amount > 0 && e.source != CoinSource.adjustment)
        .fold(0, (a, e) => a + e.amount);
    final rows = <(String, int, int, bool)>[
      for (final (h, c, t) in _demoPlayers) (h, c, t, false),
      if (mine > 0)
        (_hideOnBoards ? 'player_d3m0' : 'player', mine, total, true),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [
      for (final (i, r) in rows.indexed)
        LeaderRow(
          rank: i + 1,
          handle: r.$1,
          coins: r.$2,
          totalEarned: r.$3,
          isMe: r.$4,
        ),
    ];
  }

  static const _demoPlayers = [
    ('noura.k', 18450, 162000),
    ('abu_fahad', 15200, 71000),
    ('mira22', 12980, 64000),
    ('saeed.plays', 9800, 31000),
    ('lulu', 8120, 22500),
    ('khaled_x', 6400, 19000),
    ('dana.m', 5200, 12800),
    ('yousef7', 4100, 9400),
    ('reem', 3300, 6100),
    ('omar.r', 2500, 4800),
    ('hamad', 1900, 2600),
    ('sara_q', 1200, 1900),
  ];

  // ---------------------------------------------------------- achievements
  final Map<String, String> _sessionGames = {};
  final Map<String, int> _best = {};
  final Set<String> _achClaimed = {};
  int _spins = 0;

  int _achProgress(String id) {
    int count(bool Function(LedgerEntry) f) => _ledger.where(f).length;
    final earned = _ledger
        .where(
          (e) =>
              e.amount > 0 &&
              e.source != CoinSource.adjustment &&
              e.source != CoinSource.withdrawal &&
              !(e.note ?? '').startsWith('ach:'),
        )
        .fold(0, (a, e) => a + e.amount);
    return switch (id) {
      'first_game' || 'games_50' || 'games_100' => _gamesPlayed,
      'weekly_1' => count((e) => (e.note ?? '').startsWith('weekly:')),
      'gotd_7' => count((e) => (e.note ?? '').startsWith('gotd:')),
      'all_games' => _stats.values.where((g) => g.best > 0).length,
      'sharp_eye' => _stats['odd_one']?.best ?? 0,
      'streak_7' => _streak >= 7 ? 1 : 0,
      'earn_1k' || 'earn_10k' => earned,
      'first_cashout' =>
        _withdrawals.where((w) => w.status != WithdrawalStatus.rejected).length,
      'invite_1' || 'invite_5' => 0,
      'spin_7' => _spins,
      'ads_25' => count((e) => e.source == CoinSource.ad),
      'offer_1' => count((e) => e.source == CoinSource.offer),
      _ => 0,
    };
  }

  @override
  Future<List<Achievement>> achievements() async => [
    for (final (id, goal, coins) in Economy.achievements)
      Achievement(
        id: id,
        goal: goal,
        coins: coins,
        progress: _achProgress(id),
        claimed: _achClaimed.contains(id),
      ),
  ];

  @override
  Future<int> claimAchievement(String id) async {
    final a = (await achievements()).where((a) => a.id == id).firstOrNull;
    if (a == null || !a.ready) return 0;
    _achClaimed.add(id);
    _add(a.coins, CoinSource.daily, 'ach:$id');
    return a.coins;
  }

  @override
  Future<Map<String, int>> bestScores() async => Map.unmodifiable(_best);

  // ---------------------------------------------------------- batch 2
  final List<AppNotification> _notifs = [];
  DateTime _seenAt = DateTime.fromMillisecondsSinceEpoch(0);
  final Map<String, PromoCode> _promos = {
    'WELCOME50': const PromoCode(
      code: 'WELCOME50',
      coins: 50,
      maxUses: 1000,
      uses: 0,
    ),
  };
  final Set<String> _redeemed = {};
  DateTime? _extraSpin;
  String? _avatar;
  String? _name;
  final Map<String, String> _config = {
    'min_version': '0.0.0',
    'latest_version': '0.4.0',
  };

  void _notify(
    String kind, {
    String? title,
    String? body,
    Map<String, dynamic> data = const {},
  }) {
    _notifs.insert(
      0,
      AppNotification(
        id: 'n${_ids++}',
        kind: kind,
        title: title,
        body: body,
        data: data,
        createdAt: _clock().add(Duration(microseconds: _ids)),
      ),
    );
  }

  @override
  Future<NotificationFeed> notifications() async {
    final items = [
      for (final n in _notifs)
        AppNotification(
          id: n.id,
          kind: n.kind,
          title: n.title,
          body: n.body,
          data: n.data,
          createdAt: n.createdAt,
          unread: n.createdAt.isAfter(_seenAt),
        ),
    ];
    return NotificationFeed(
      unread: items.where((n) => n.unread).length,
      items: items,
    );
  }

  @override
  Future<void> markNotificationsRead() async =>
      _seenAt = _clock().add(const Duration(days: 1));

  @override
  Future<int> redeemPromo(String code) async {
    final c = code.trim().toUpperCase();
    final p = _promos[c];
    if (p == null || (p.expiresAt != null && p.expiresAt!.isBefore(_clock()))) {
      throw RewardsException('bad_promo');
    }
    if (p.uses >= p.maxUses) throw RewardsException('promo_used_up');
    if (!_redeemed.add(c)) throw RewardsException('promo_already_used');
    _promos[c] = PromoCode(
      code: c,
      coins: p.coins,
      maxUses: p.maxUses,
      uses: p.uses + 1,
      expiresAt: p.expiresAt,
    );
    _add(p.coins, CoinSource.adjustment, 'promo:$c');
    return p.coins;
  }

  DateTime? _lastAdAt() => _ledger
      .where((e) => e.source == CoinSource.ad)
      .map((e) => e.createdAt)
      .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);

  @override
  Future<bool> extraSpinAvailable() async {
    final spin = _lastSpin, now = _clock();
    if (spin == null || !_sameDay(spin, now)) return false;
    if (_extraSpin != null && _sameDay(_extraSpin!, now)) return false;
    final ad = _lastAdAt();
    return ad != null && !ad.isBefore(spin) && _adsAfterSpin > 0;
  }

  int _adsAfterSpin = 0;

  @override
  Future<SpinResult> spinWheelExtra() async {
    if (!await extraSpinAvailable()) throw RewardsException('no_extra_spin');
    _extraSpin = _clock();
    final slot = Economy.pickSpinSlot(_rng.nextDouble() * 100);
    final coins = Economy.spinCoins[slot];
    _add(coins, CoinSource.daily, 'spin2');
    return SpinResult(slot: slot, coins: coins);
  }

  @override
  Future<Map<String, String>> appConfig() async => Map.unmodifiable(_config);

  static final _nameRule = RegExp(r'^[\p{L}\p{N}._]{3,20}$', unicode: true);

  @override
  Future<void> updateProfile({String? name, String? avatar}) async {
    final n = name?.trim();
    if (n != null && n.isNotEmpty && !_nameRule.hasMatch(n)) {
      throw RewardsException('bad_name');
    }
    if (avatar != null && !avatarIds.contains(avatar)) {
      throw RewardsException('bad_avatar');
    }
    if (n != null && n.isNotEmpty) _name = n;
    if (avatar != null) _avatar = avatar;
  }

  @override
  Future<List<Invite>> invites() async => const [];

  @override
  Future<void> adminBroadcast(String title, String body) async {
    if (title.trim().isEmpty) throw RewardsException('bad_message');
    _notify('broadcast', title: title.trim(), body: body.trim());
  }

  @override
  Future<void> adminCreatePromo(
    String code,
    int coins, {
    required int maxUses,
    int? days,
  }) async {
    final c = code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{4,16}$').hasMatch(c) ||
        coins < 1 ||
        coins > 5000 ||
        maxUses < 1) {
      throw RewardsException('bad_promo');
    }
    if (_promos.containsKey(c)) throw RewardsException('promo_exists');
    _promos[c] = PromoCode(
      code: c,
      coins: coins,
      maxUses: maxUses,
      uses: 0,
      expiresAt: days == null ? null : _clock().add(Duration(days: days)),
    );
  }

  @override
  Future<List<PromoCode>> adminPromos() async =>
      _promos.values.toList().reversed.toList();

  AdminPlayer _me({bool withLedger = false}) => AdminPlayer(
    userId: userId,
    handle: _name ?? 'player',
    email: 'demo@vello.app',
    isBanned: _banned,
    balance: _balance,
    games: _gamesPlayed,
    ledger: withLedger ? List.unmodifiable(_ledger) : const [],
    note: _note,
  );

  String? _note;

  @override
  Future<void> adminSetNote(String id, String note) async {
    if (id != userId) throw RewardsException('not_found');
    final v = note.trim();
    _note = v.isEmpty ? null : (v.length > 1000 ? v.substring(0, 1000) : v);
  }

  @override
  Future<List<AdminPlayer>> adminTopEarners() async {
    final now = _clock();
    final start = DateTime(now.year, now.month, now.day);
    final today = _ledger
        .where(
          (e) =>
              e.amount > 0 &&
              e.source != CoinSource.adjustment &&
              e.source != CoinSource.withdrawal &&
              !e.createdAt.isBefore(start),
        )
        .fold(0, (a, e) => a + e.amount);
    if (today == 0) return const [];
    final me = _me();
    return [
      AdminPlayer(
        userId: me.userId,
        handle: me.handle,
        email: me.email,
        isBanned: me.isBanned,
        balance: me.balance,
        games: _gameDates.where((d) => !d.isBefore(start)).length,
        todayCoins: today,
      ),
    ];
  }

  @override
  Future<List<AdminPlayer>> adminFindPlayers(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];
    final me = _me();
    return me.handle.contains(q) || me.email!.contains(q) ? [me] : const [];
  }

  @override
  Future<AdminPlayer> adminPlayer(String id) async {
    if (id != userId) throw RewardsException('not_found');
    return _me(withLedger: true);
  }

  @override
  Future<void> adminAdjustCoins(String id, int amount, String reason) async {
    if (amount == 0 || reason.trim().isEmpty) {
      throw RewardsException('bad_adjustment');
    }
    if (_balance + amount < 0) throw RewardsException('insufficient_balance');
    _add(amount, CoinSource.adjustment, 'admin');
    _log('adjust', id, {'amount': amount, 'reason': reason.trim()});
  }

  @override
  Future<void> adminSetConfig(String key, String value) async =>
      _config[key] = value;

  @override
  Future<DateTime> adminStartBoost(int hours) async {
    if (hours < 1 || hours > 24) throw RewardsException('bad_config');
    _log('boost', 'start', {'hours': hours});
    final until = _clock().add(Duration(hours: hours));
    _config['boost_until'] = until.toUtc().toIso8601String();
    return until;
  }

  @override
  Future<void> adminStopBoost() async => _config['boost_until'] = '';

  @override
  Future<void> adminSetNotice(String text) async {
    final t = text.trim();
    if (t.length > 200) throw RewardsException('bad_message');
    _config['notice'] = t;
    _log('notice', 'all', {'text': t});
  }

  final List<AdminAction> _actions = [];

  void _log(String action, String target, Map<String, dynamic> detail) =>
      _actions.insert(
        0,
        AdminAction(
          action: action,
          target: target,
          detail: detail,
          createdAt: _clock(),
          admin: _name ?? 'owner',
        ),
      );

  @override
  Future<List<AdminAction>> adminActivity() async =>
      List.unmodifiable(_actions);

  final List<SupportTicket> _tickets = [];

  @override
  Future<void> submitTicket(String topic, String message) async {
    final m = message.trim();
    if (!SupportTicket.topics.contains(topic) || m.length < 5) {
      throw RewardsException('bad_ticket');
    }
    _tickets.add(
      SupportTicket(
        id: 't${_ids++}',
        userId: userId,
        handle: _name ?? 'player',
        topic: topic,
        message: m,
        createdAt: _clock(),
      ),
    );
  }

  @override
  Future<List<SupportTicket>> adminTickets() async =>
      List.unmodifiable(_tickets);

  @override
  Future<void> adminCloseTicket(String id, {String? reply}) async {
    final before = _tickets.length;
    _tickets.removeWhere((t) => t.id == id);
    if (_tickets.length == before) throw RewardsException('not_found');
    final r = reply?.trim() ?? '';
    if (r.isNotEmpty) _notify('support_reply', body: r);
  }

  // ---------------------------------------------------------- lucky spin
  DateTime? _lastSpin;
  final Random _rng = Random();

  @override
  Future<bool> spinAvailable() async =>
      _lastSpin == null || !_sameDay(_lastSpin!, _clock());

  @override
  Future<SpinResult> spinWheel() async {
    if (!await spinAvailable()) throw RewardsException('already_spun');
    _lastSpin = _clock();
    _adsAfterSpin = 0;
    _spins++;
    final slot = Economy.pickSpinSlot(_rng.nextDouble() * 100);
    final coins = Economy.spinCoins[slot];
    _add(coins, CoinSource.daily, 'spin');
    return SpinResult(slot: slot, coins: coins);
  }

  // ---------------------------------------------------------- owner tools
  // Demo mode treats the only (local) player as the owner, so the panel
  // can be tried without a server.
  bool _banned = false;

  @override
  Future<bool> isAdmin() async => true;

  AdminWithdrawal _asAdmin(Withdrawal w) => AdminWithdrawal(
    id: w.id,
    userId: userId,
    handle: 'player',
    coins: w.coins,
    usdCents: w.coins ~/ 10,
    method: w.method,
    destination: w.destination,
    status: w.status,
    createdAt: w.createdAt,
    brand: w.brand,
    rejectReason: w.rejectReason,
    isBanned: _banned,
    accountDays: 0,
    earnedBySource: {
      for (final src in CoinSource.values)
        if (src != CoinSource.withdrawal && src != CoinSource.adjustment)
          src.name: _ledger
              .where((e) => e.source == src && e.amount > 0)
              .fold(0, (a, e) => a + e.amount),
    }..removeWhere((_, v) => v == 0),
  );

  static const _open = {
    WithdrawalStatus.pending,
    WithdrawalStatus.reviewing,
    WithdrawalStatus.approved,
  };

  @override
  Future<AdminStats> adminStats() async {
    final open = _withdrawals.where((w) => _open.contains(w.status));
    final now = _clock();
    return AdminStats(
      users: 1,
      newToday: 0,
      activeToday: _ledger.any((e) => _sameDay(e.createdAt, now)) ? 1 : 0,
      coinsToday: _ledger
          .where(
            (e) =>
                e.amount > 0 &&
                _sameDay(e.createdAt, now) &&
                e.source != CoinSource.adjustment,
          )
          .fold(0, (a, e) => a + e.amount),
      coinsOutstanding: _balance,
      pendingCount: open.length,
      pendingCents: open.fold(0, (a, w) => a + w.coins ~/ 10),
      paidCents: _withdrawals
          .where((w) => w.status == WithdrawalStatus.paid)
          .fold(0, (a, w) => a + w.coins ~/ 10),
    );
  }

  @override
  Future<List<AdminWithdrawal>> adminWithdrawals({
    String status = 'open',
  }) async => [
    for (final w in _withdrawals.reversed)
      if (status == 'all' ||
          (status == 'open' && _open.contains(w.status)) ||
          w.status.name == status)
        _asAdmin(w),
  ];

  @override
  Future<void> adminUpdateWithdrawal(
    String id,
    WithdrawalStatus status, {
    String? reason,
  }) async {
    final i = _withdrawals.indexWhere((w) => w.id == id);
    if (i < 0) throw RewardsException('not_found');
    final w = _withdrawals[i];
    if (w.status == WithdrawalStatus.paid ||
        w.status == WithdrawalStatus.rejected) {
      throw RewardsException('already_final');
    }
    if (status == WithdrawalStatus.pending) {
      throw RewardsException('bad_status');
    }
    if (status == WithdrawalStatus.rejected &&
        (reason == null || reason.trim().isEmpty)) {
      throw RewardsException('reason_required');
    }
    _withdrawals[i] = Withdrawal(
      id: w.id,
      coins: w.coins,
      method: w.method,
      destination: w.destination,
      status: status,
      createdAt: w.createdAt,
      brand: w.brand,
      rejectReason: status == WithdrawalStatus.rejected ? reason!.trim() : null,
    );
    if (status == WithdrawalStatus.rejected) {
      _add(w.coins, CoinSource.adjustment, 'refund:${w.id}');
    }
    if (status == WithdrawalStatus.paid ||
        status == WithdrawalStatus.rejected) {
      _notify(
        'cashout_${status.name}',
        data: {'usd_cents': w.coins ~/ 10, 'brand': w.brand, 'reason': reason},
      );
    }
  }

  @override
  Future<void> adminSetBanned(
    String userId,
    bool banned, {
    String? reason,
  }) async => _banned = banned;

  @override
  Future<void> deleteAccount() async {
    _ledger.clear();
    _withdrawals.clear();
    _offerProgress.clear();
    _referredBy = null;
    _gamesPlayed = 0;
  }
}

/// Preview catalog for demo mode. Real offers, their artwork and payouts come
/// from the offerwall provider at run time; these show what the screen looks
/// like with the kind of games providers carry.
const demoGameOffers = <GameOffer>[
  GameOffer(
    id: 'cod_mobile',
    badge: 'hot',
    title: 'Call of Duty: Mobile',
    studio: 'Activision',
    genre: 'genre_shooter',
    color: 0xFF4B5320,
    daysToComplete: 30,
    steps: [
      OfferStep('install', 50),
      OfferStep('level', 300, n: 5),
      OfferStep('level', 900, n: 15),
      OfferStep('level', 2500, n: 30),
    ],
  ),
  GameOffer(
    id: 'minecraft',
    title: 'Minecraft',
    studio: 'Mojang',
    genre: 'genre_sandbox',
    color: 0xFF5B8C32,
    daysToComplete: 14,
    steps: [
      OfferStep('purchase', 2000),
      OfferStep('days', 400, n: 3),
      OfferStep('days', 1200, n: 7),
    ],
  ),
  GameOffer(
    id: 'clash_of_clans',
    badge: 'hot',
    title: 'Clash of Clans',
    studio: 'Supercell',
    genre: 'genre_strategy',
    color: 0xFF2F6FD6,
    daysToComplete: 45,
    steps: [
      OfferStep('install', 50),
      OfferStep('townhall', 800, n: 5),
      OfferStep('townhall', 3200, n: 8),
      OfferStep('townhall', 6000, n: 10),
    ],
  ),
  GameOffer(
    id: 'pubg_mobile',
    title: 'PUBG Mobile',
    studio: 'Krafton',
    genre: 'genre_battle',
    color: 0xFFC98A00,
    daysToComplete: 21,
    steps: [
      OfferStep('install', 50),
      OfferStep('level', 600, n: 10),
      OfferStep('win', 1500, n: 1),
    ],
  ),
  GameOffer(
    id: 'roblox',
    badge: 'new',
    title: 'Roblox',
    studio: 'Roblox Corp.',
    genre: 'genre_social',
    color: 0xFFD6332B,
    daysToComplete: 7,
    steps: [OfferStep('install', 30), OfferStep('days', 300, n: 3)],
  ),
];

/// Talks to Supabase. Every write is a Postgres function (RPC) that runs
/// server-side checks; tables are read-only for the app (row-level security).
class SupabaseRewardsRepository implements RewardsRepository {
  SupabaseRewardsRepository(this._db);
  final SupabaseClient _db;

  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw RewardsException('not_signed_in');
    return id;
  }

  Future<T> _rpc<T>(String fn, [Map<String, dynamic>? params]) async {
    try {
      return await _db.rpc(fn, params: params) as T;
    } on PostgrestException catch (e) {
      throw RewardsException(e.message);
    }
  }

  @override
  Future<int> balance() async {
    final row = await _db
        .from('balances')
        .select('coins')
        .eq('user_id', _uid)
        .maybeSingle();
    return (row?['coins'] as int?) ?? 0;
  }

  @override
  Future<List<LedgerEntry>> history() async {
    final rows = await _db
        .from('coin_ledger')
        .select()
        .eq('user_id', _uid)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(LedgerEntry.fromMap).toList();
  }

  @override
  Future<List<Withdrawal>> withdrawals() async {
    final rows = await _db
        .from('withdrawals')
        .select()
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return rows.map(Withdrawal.fromMap).toList();
  }

  @override
  Future<String> startGame(String game) =>
      _rpc<String>('start_game', {'p_game': game});

  @override
  Future<int> finishGame(String sessionId, int score) =>
      _rpc<int>('finish_game', {'p_session_id': sessionId, 'p_score': score});

  @override
  Future<int> claimDailyBonus() => _rpc<int>('claim_daily_bonus');

  @override
  Future<DailyStatus> dailyStatus() async => DailyStatus.fromJson(
    Map<String, dynamic>.from(await _rpc<Map>('daily_status')),
  );

  @override
  Future<List<Mission>> missions() async {
    final rows = await _rpc<List<dynamic>>('daily_missions');
    return [
      for (final r in rows)
        Mission.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<int> claimMission(String id) =>
      _rpc<int>('claim_mission', {'p_id': id});

  @override
  Future<Withdrawal> requestWithdrawal({
    required int coins,
    required PayoutMethod method,
    required String destination,
    String? brand,
  }) async {
    final id = await _rpc<String>('request_withdrawal', {
      'p_coins': coins,
      'p_method': method == PayoutMethod.giftCard ? 'gift_card' : 'paypal',
      'p_destination': destination,
      'p_brand': brand ?? (method == PayoutMethod.paypal ? 'paypal' : null),
    });
    final row = await _db.from('withdrawals').select().eq('id', id).single();
    return Withdrawal.fromMap(row);
  }

  @override
  String get userId => _uid;

  @override
  Future<int> adsLeftToday() => _rpc<int>('ads_left_today');

  @override
  Future<void> afterAdWatched() =>
      Future<void>.delayed(const Duration(seconds: 2));

  @override
  Future<Profile> profile() async {
    final row = await _db.rpc('my_profile') as Map<String, dynamic>;
    return Profile(
      referralCode: row['referral_code'] as String,
      displayName: row['display_name'] as String?,
      avatar: row['avatar'] as String?,
      referredBy: row['referred_by_code'] as String?,
      totalEarned: (row['total_earned'] as int?) ?? 0,
      gamesPlayed: (row['games_played'] as int?) ?? 0,
      joinedAt: DateTime.tryParse(row['joined_at'] as String? ?? ''),
      hideOnBoards: row['hide_on_boards'] as bool? ?? false,
    );
  }

  @override
  Future<void> setBoardPrivacy(bool hide) =>
      _rpc<void>('set_board_privacy', {'p_hide': hide});

  @override
  Future<void> applyReferralCode(String code) =>
      _rpc<void>('apply_referral_code', {'p_code': code.trim().toUpperCase()});

  /// TODO: replace with the chosen survey/offerwall provider SDK
  /// (e.g. BitLabs, CPX Research, AdGem). They render their own lists.
  @override
  Future<List<EarnTask>> earnTasks() async => const [];

  // Filled by the offerwall provider's SDK/API once an account is set up.
  @override
  Future<List<GameOffer>> gameOffers() async => const [];

  @override
  Future<void> deleteAccount() => _rpc<void>('delete_my_account');

  @override
  Future<List<Achievement>> achievements() async {
    final rows = await _rpc<List<dynamic>>('achievements');
    return [
      for (final r in rows)
        Achievement.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<int> claimAchievement(String id) =>
      _rpc<int>('claim_achievement', {'p_id': id});

  @override
  Future<Map<String, int>> bestScores() async {
    final m = await _rpc<Map>('my_best_scores');
    return {
      for (final e in m.entries) e.key as String: (e.value as num).toInt(),
    };
  }

  @override
  Future<NotificationFeed> notifications() async {
    final m = Map<String, dynamic>.from(await _rpc<Map>('my_notifications'));
    return NotificationFeed(
      unread: (m['unread'] as num?)?.toInt() ?? 0,
      items: [
        for (final r in (m['items'] as List?) ?? const [])
          AppNotification.fromJson(Map<String, dynamic>.from(r as Map)),
      ],
    );
  }

  @override
  Future<void> markNotificationsRead() => _rpc<void>('mark_notifications_read');

  @override
  Future<int> redeemPromo(String code) =>
      _rpc<int>('redeem_promo', {'p_code': code.trim().toUpperCase()});

  @override
  Future<bool> extraSpinAvailable() => _rpc<bool>('extra_spin_available');

  @override
  Future<SpinResult> spinWheelExtra() async => SpinResult.fromJson(
    Map<String, dynamic>.from(await _rpc<Map>('spin_wheel_extra')),
  );

  @override
  Future<Map<String, String>> appConfig() async {
    final m = await _rpc<Map>('get_app_config');
    return {for (final e in m.entries) e.key as String: '${e.value}'};
  }

  @override
  Future<void> updateProfile({String? name, String? avatar}) =>
      _rpc<void>('update_profile', {'p_name': name, 'p_avatar': avatar});

  @override
  Future<List<Invite>> invites() async {
    final rows = await _rpc<List<dynamic>>('my_invites');
    return [
      for (final r in rows)
        Invite.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<void> adminBroadcast(String title, String body) =>
      _rpc<void>('admin_broadcast', {'p_title': title, 'p_body': body});

  @override
  Future<void> adminCreatePromo(
    String code,
    int coins, {
    required int maxUses,
    int? days,
  }) => _rpc<void>('admin_create_promo', {
    'p_code': code,
    'p_coins': coins,
    'p_max_uses': maxUses,
    'p_days': days,
  });

  @override
  Future<List<PromoCode>> adminPromos() async {
    final rows = await _rpc<List<dynamic>>('admin_promos');
    return [
      for (final r in rows)
        PromoCode.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<List<AdminPlayer>> adminFindPlayers(String query) async {
    final rows = await _rpc<List<dynamic>>('admin_find_players', {
      'p_query': query,
    });
    return [
      for (final r in rows)
        AdminPlayer.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<void> adminSetNote(String userId, String note) =>
      _rpc<void>('admin_set_note', {'p_user': userId, 'p_note': note});

  @override
  Future<AdminPlayer> adminPlayer(String userId) async => AdminPlayer.fromJson(
    Map<String, dynamic>.from(
      await _rpc<Map>('admin_player', {'p_user': userId}),
    ),
  );

  @override
  Future<void> adminAdjustCoins(String userId, int amount, String reason) =>
      _rpc<void>('admin_adjust_coins', {
        'p_user': userId,
        'p_amount': amount,
        'p_reason': reason,
      });

  @override
  Future<void> adminSetConfig(String key, String value) =>
      _rpc<void>('admin_set_config', {'p_key': key, 'p_value': value});

  @override
  Future<DateTime> adminStartBoost(int hours) async => DateTime.parse(
    await _rpc<String>('admin_start_boost', {'p_hours': hours}),
  );

  @override
  Future<void> adminStopBoost() => _rpc<void>('admin_stop_boost');

  @override
  Future<void> adminSetNotice(String text) =>
      _rpc<void>('admin_set_notice', {'p_text': text});

  @override
  Future<List<AdminAction>> adminActivity() async => [
    for (final m in await _rpc<List>('admin_activity'))
      AdminAction.fromJson(Map<String, dynamic>.from(m as Map)),
  ];

  @override
  Future<void> submitTicket(String topic, String message) =>
      _rpc<void>('submit_ticket', {'p_topic': topic, 'p_message': message});

  @override
  Future<List<SupportTicket>> adminTickets() async {
    final rows = await _rpc<List<dynamic>>('admin_tickets', {
      'p_status': 'open',
    });
    return [
      for (final r in rows)
        SupportTicket.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<void> adminCloseTicket(String id, {String? reply}) => _rpc<void>(
    'admin_close_ticket',
    {'p_id': int.parse(id), 'p_reply': reply},
  );

  @override
  Future<bool> spinAvailable() => _rpc<bool>('spin_available');

  @override
  Future<SpinResult> spinWheel() async => SpinResult.fromJson(
    Map<String, dynamic>.from(await _rpc<Map>('spin_wheel')),
  );

  @override
  Future<bool> isAdmin() async {
    if (_db.auth.currentUser == null) return false;
    return _rpc<bool>('am_i_admin');
  }

  @override
  Future<AdminStats> adminStats() async => AdminStats.fromJson(
    Map<String, dynamic>.from(await _rpc<Map>('admin_stats')),
  );

  @override
  Future<WeeklyChallenge> weeklyChallenge() async => WeeklyChallenge.fromJson(
    Map<String, dynamic>.from(await _rpc<Map>('weekly_challenge')),
  );

  @override
  Future<int> claimWeeklyChallenge() => _rpc<int>('claim_weekly_challenge');

  @override
  Future<List<GameStat>> gameStats() async => [
    for (final m in await _rpc<List>('my_game_stats'))
      GameStat.fromJson(Map<String, dynamic>.from(m as Map)),
  ];

  @override
  Future<List<DailyPoint>> adminDaily({int days = 7}) async => [
    for (final m in await _rpc<List>('admin_daily', {'p_days': days}))
      DailyPoint.fromJson(Map<String, dynamic>.from(m as Map)),
  ];

  @override
  Future<List<AdminWithdrawal>> adminWithdrawals({
    String status = 'open',
  }) async {
    final rows = await _rpc<List<dynamic>>('admin_withdrawals', {
      'p_status': status,
    });
    return [
      for (final r in rows)
        AdminWithdrawal.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<void> adminUpdateWithdrawal(
    String id,
    WithdrawalStatus status, {
    String? reason,
  }) => _rpc<void>('admin_update_withdrawal', {
    'p_id': id,
    'p_status': status.name,
    'p_reason': reason,
  });

  @override
  Future<void> adminSetBanned(String userId, bool banned, {String? reason}) =>
      _rpc<void>('admin_set_banned', {
        'p_user': userId,
        'p_banned': banned,
        'p_reason': reason,
      });

  @override
  Future<List<LeaderRow>> allTimeLeaderboard() async {
    final rows = await _rpc<List<dynamic>>('alltime_leaderboard');
    return [
      for (final r in rows)
        LeaderRow.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<List<LeaderRow>> weeklyLeaderboard() async {
    final rows = await _rpc<List<dynamic>>('weekly_leaderboard');
    return [
      for (final r in rows)
        LeaderRow.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<int> cancelWithdrawal(String id) =>
      _rpc<int>('cancel_withdrawal', {'p_id': id});

  @override
  Future<List<RecentPayout>> recentPayouts() async {
    final rows = await _rpc<List<dynamic>>('recent_payouts');
    return [
      for (final r in rows)
        RecentPayout.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<List<(CoinSource, int)>> earningsBreakdown() async =>
      parseBreakdown(await _rpc<List<dynamic>>('my_earnings_breakdown'));

  @override
  Future<List<AdminPlayer>> adminTopEarners() async {
    final rows = await _rpc<List<dynamic>>('admin_top_earners');
    return [
      for (final r in rows)
        AdminPlayer.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  @override
  Future<PlayerCard?> playerCard(String handle) async {
    final m = await _db.rpc('player_card', params: {'p_handle': handle});
    if (m == null) return null;
    return PlayerCard.fromJson(Map<String, dynamic>.from(m as Map));
  }

  @override
  Future<Map<String, int>> dailyCoins() async {
    final m = Map<String, dynamic>.from(await _db.rpc('my_daily_coins') as Map);
    return {for (final e in m.entries) e.key: (e.value as num).toInt()};
  }

  @override
  Future<(int, int)> monthCompare() async {
    final m = Map<String, dynamic>.from(
      await _db.rpc('my_month_compare') as Map,
    );
    return ((m['this_month'] as num).toInt(), (m['last_month'] as num).toInt());
  }

  @override
  Future<(int, int)> weekCompare() async {
    final m = Map<String, dynamic>.from(
      await _db.rpc('my_week_compare') as Map,
    );
    return ((m['this_week'] as num).toInt(), (m['last_week'] as num).toInt());
  }

  @override
  Future<List<LeaderRow>> friendsLeaderboard() async {
    final rows = await _rpc<List<dynamic>>('friends_leaderboard');
    return [
      for (final r in rows)
        LeaderRow.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }
}
