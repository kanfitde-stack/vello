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

  Future<List<EarnTask>> earnTasks();

  /// "Play a real game" offers with step-by-step rewards.
  Future<List<GameOffer>> gameOffers();

  /// Permanently deletes the account and all its coins (store rules require
  /// in-app account deletion).
  Future<void> deleteAccount();

  /// Top 50 players by coins earned this week (Monday to now), plus the
  /// signed-in player's own row if they are outside the top 50.
  Future<List<LeaderRow>> weeklyLeaderboard();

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
}

/// In-memory backend so the app runs with no server (development, tests,
/// store screenshots). Mirrors the server rules in a simplified way.
class DemoRewardsRepository implements RewardsRepository {
  DemoRewardsRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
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
    return id;
  }

  @override
  Future<int> finishGame(String sessionId, int score) async {
    if (_sessions.remove(sessionId) == null) {
      throw RewardsException('invalid_session');
    }
    _gamesPlayed++;
    _gameDates.add(_clock());
    final left = Economy.dailyGameCap - _gameCoinsToday();
    var coins = Economy.coinsForScore(score);
    if (coins > left) coins = left < 0 ? 0 : left;
    if (coins > 0) _add(coins, CoinSource.game);
    return coins;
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
    if (coins > _balance) throw RewardsException('insufficient_balance');
    if (destination.trim().isEmpty) throw RewardsException('bad_destination');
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
    if (_adsToday() >= Economy.adsPerDay)
      throw RewardsException('daily_ad_limit');
    _add(Economy.coinsPerAd, CoinSource.ad);
  }

  @override
  Future<Profile> profile() async => Profile(
    referralCode: 'VELLO7K2',
    displayName: 'Player',
    referredBy: _referredBy,
    totalEarned: _ledger
        .where((e) => e.amount > 0 && e.source != CoinSource.adjustment)
        .fold(0, (a, e) => a + e.amount),
    gamesPlayed: _gamesPlayed,
  );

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
      if (mine > 0) ('player', mine, total, true),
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
      referredBy: row['referred_by_code'] as String?,
      totalEarned: (row['total_earned'] as int?) ?? 0,
      gamesPlayed: (row['games_played'] as int?) ?? 0,
    );
  }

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
  Future<List<LeaderRow>> weeklyLeaderboard() async {
    final rows = await _rpc<List<dynamic>>('weekly_leaderboard');
    return [
      for (final r in rows)
        LeaderRow.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }
}
