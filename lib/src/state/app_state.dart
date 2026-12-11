import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import '../data/ads.dart';
import '../data/auth_gateway.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../version.dart';

/// App-wide state: balance, history and withdrawals, refreshed from the
/// repository after every action, plus small device settings.
class AppState extends ChangeNotifier {
  AppState(
    this.repo, {
    SharedPreferences? prefs,
    bool? seenOnboarding,
    this.auth,
    AdService? ads,
  }) : _prefs = prefs,
       ads = ads ?? FakeAdService(),
       seenOnboarding = seenOnboarding ?? prefs?.getBool(_kOnboarding) ?? false,
       locale = Locale(prefs?.getString(_kLang) ?? 'ar') {
    // A fresh install has nothing "new" to show; only updates do.
    if (prefs != null &&
        prefs.getString(_kWhatsNew) == null &&
        !this.seenOnboarding) {
      prefs.setString(_kWhatsNew, appVersion);
    }
    _authSub = auth?.changes.listen((_) async {
      notifyListeners();
      if (auth!.signedIn) await refresh();
    });
  }

  /// Null in demo mode (no login needed).
  final AuthGateway? auth;
  StreamSubscription<bool>? _authSub;

  bool get needsLogin => auth != null && !auth!.signedIn;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  static const _kOnboarding = 'seen_onboarding';
  static const _kLang = 'lang';
  static const _kTheme = 'theme_mode';

  /// 'system', 'light' or 'dark'.
  late String themeMode = _prefs?.getString(_kTheme) ?? 'system';

  void setThemeMode(String mode) {
    themeMode = mode;
    _prefs?.setString(_kTheme, mode);
    notifyListeners();
  }

  final RewardsRepository repo;
  final AdService ads;
  final SharedPreferences? _prefs;

  int balance = 0;

  /// Unread messages for the bell badge.
  int unreadNotifs = 0;

  /// Server settings (min_version, latest_version).
  Map<String, String> config = const {};

  /// This build is older than the server's minimum: block and ask to update.
  bool get updateRequired =>
      isOlderVersion(appVersion, config['min_version'] ?? '0.0.0');

  /// A newer version exists (soft banner).
  bool get updateAvailable =>
      isOlderVersion(appVersion, config['latest_version'] ?? '0.0.0');

  Future<void> loadConfig() async {
    try {
      config = await repo.appConfig();
      notifyListeners();
    } catch (_) {
      // Offline or older server: keep going.
    }
  }

  /// Lifetime coins earned (drives the player level).
  int lifetimeEarned = 0;

  /// Set when the player reaches a new level; the shell shows a
  /// celebration and clears it.
  PlayerTier? levelUp;

  static const _kTier = 'tier';
  static const _kGoalBrand = 'goal_brand';
  static const _kGoalUsd = 'goal_usd';

  /// Cash out goal picked on home (brand from [rewardOptions], USD amount).
  String? get goalBrand => _prefs?.getString(_kGoalBrand) ?? _memGoal?.$1;
  int? get goalUsd => _prefs?.getInt(_kGoalUsd) ?? _memGoal?.$2;
  (String, int)? _memGoal;

  Future<void> setGoal(String brand, int usd) async {
    _memGoal = (brand, usd);
    await _prefs?.setString(_kGoalBrand, brand);
    await _prefs?.setInt(_kGoalUsd, usd);
    notifyListeners();
  }

  String? _lastTier;

  /// Off in most widget tests, where coins are added in bulk.
  bool celebrateLevels = true;

  void _checkLevel() {
    final tier = tierFor(lifetimeEarned);
    final before = _prefs?.getString(_kTier) ?? _lastTier;
    if (before != null && before != tier.key) {
      final oldIndex = playerTiers.indexWhere((t) => t.key == before);
      if (celebrateLevels && playerTiers.indexOf(tier) > oldIndex) {
        levelUp = tier;
      }
    }
    _lastTier = tier.key;
    _prefs?.setString(_kTier, tier.key);
  }

  List<LedgerEntry> history = const [];
  List<Withdrawal> withdrawals = const [];
  Locale locale;
  bool seenOnboarding;

  bool _loadedOnce = false;

  /// The last refresh failed (no network or server down).
  bool offline = false;

  /// When this session started (drives the break reminder).
  DateTime openedAt = DateTime.now();
  bool _breakShown = false;

  /// Off in most widget tests: break reminder and rating question.
  bool prompts = true;

  /// True once, after an hour in the app, if the player keeps the reminder on.
  bool takeBreakDue([DateTime? now]) {
    if (!prompts || _breakShown || !pref('break_reminder')) return false;
    final due =
        (now ?? DateTime.now()).difference(openedAt) >=
        const Duration(minutes: 60);
    if (due) _breakShown = true;
    return due;
  }

  /// Ask "Enjoying Vello?" once, after the first cash out request.
  bool get shouldAskRating => prompts && !pref('asked_rating', def: false);
  Future<void> markAskedRating() => setPref('asked_rating', true);

  /// Balance hidden on home (privacy in public).
  bool get hideBalance => pref('hide_balance', def: false);
  void toggleHideBalance() => setPref('hide_balance', !hideBalance);

  static const _kSaved = 'saved_offers';
  Set<String> _memSaved = {};

  /// Offers the player saved for later.
  Set<String> get savedOffers =>
      _prefs?.getStringList(_kSaved)?.toSet() ?? _memSaved;
  bool isSaved(String offerId) => savedOffers.contains(offerId);
  void toggleSaved(String offerId) {
    final next = {...savedOffers};
    if (!next.remove(offerId)) next.add(offerId);
    _memSaved = next;
    _prefs?.setStringList(_kSaved, next.toList());
    notifyListeners();
  }

  static const _kHidden = 'hidden_offers';
  Set<String> _memHidden = {};

  /// Offers the player is not interested in; left out of the list.
  Set<String> get hiddenOffers =>
      _prefs?.getStringList(_kHidden)?.toSet() ?? _memHidden;
  bool isHidden(String offerId) => hiddenOffers.contains(offerId);
  void toggleHidden(String offerId) {
    final next = {...hiddenOffers};
    if (!next.remove(offerId)) next.add(offerId);
    _memHidden = next;
    _prefs?.setStringList(_kHidden, next.toList());
    notifyListeners();
  }

  static const _kFavGames = 'fav_games';
  Set<String> _memFav = {};

  /// Games the player pinned to the top of the Games tab.
  Set<String> get favGames =>
      _prefs?.getStringList(_kFavGames)?.toSet() ?? _memFav;
  bool isFavGame(String id) => favGames.contains(id);
  void toggleFavGame(String id) {
    final next = {...favGames};
    if (!next.remove(id)) next.add(id);
    _memFav = next;
    _prefs?.setStringList(_kFavGames, next.toList());
    notifyListeners();
  }

  static const _kWhatsNew = 'whats_new_seen';
  String? _memWhatsNew;

  /// "What's new" card on home: once per app version, after an update.
  bool get showWhatsNew =>
      prompts && (_prefs?.getString(_kWhatsNew) ?? _memWhatsNew) != appVersion;
  void dismissWhatsNew() {
    _memWhatsNew = appVersion;
    _prefs?.setString(_kWhatsNew, appVersion);
    notifyListeners();
  }

  static const _kRecapSeen = 'recap_seen';
  String? _memRecap;

  /// Day (yyyy-mm-dd) the player closed the "yesterday" recap.
  String? get recapSeen => _prefs?.getString(_kRecapSeen) ?? _memRecap;
  void dismissRecap(String day) {
    _memRecap = day;
    _prefs?.setString(_kRecapSeen, day);
    notifyListeners();
  }

  static const _kLastGame = 'last_game';
  String? _memLastGame;

  /// The game played most recently, offered again on home.
  String? get lastGame => _prefs?.getString(_kLastGame) ?? _memLastGame;
  void rememberGame(String id) {
    if (lastGame == id) return;
    _memLastGame = id;
    _prefs?.setString(_kLastGame, id);
    notifyListeners();
  }

  static const _kEmail = 'last_payout_email';
  String? _memEmail;

  /// Email used for the last cash out, filled in next time.
  String? get lastEmail => _prefs?.getString(_kEmail) ?? _memEmail;
  void setLastEmail(String email) {
    _memEmail = email;
    _prefs?.setString(_kEmail, email);
  }

  Future<void> refresh() async {
    if (needsLogin) return;
    try {
      await _load();
      offline = false;
    } catch (_) {
      offline = true;
    }
    notifyListeners();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      repo.balance(),
      repo.history(),
      repo.withdrawals(),
      repo.profile().then<Profile?>((p) => p).catchError((_) => null),
      repo
          .notifications()
          .then<NotificationFeed?>((f) => f)
          .catchError((_) => null),
    ]);
    final feed = results[4] as NotificationFeed?;
    if (feed != null) unreadNotifs = feed.unread;
    final newBalance = results[0] as int;
    // A light tap when coins land (if vibration is on).
    if (newBalance > balance && _loadedOnce && pref('vibration')) {
      HapticFeedback.lightImpact();
    }
    _loadedOnce = true;
    balance = newBalance;
    history = results[1] as List<LedgerEntry>;
    withdrawals = results[2] as List<Withdrawal>;
    final profile = results[3] as Profile?;
    if (profile != null) {
      lifetimeEarned = profile.totalEarned;
      _checkLevel();
    }
  }

  Future<T> run<T>(Future<T> Function(RewardsRepository r) action) async {
    final result = await action(repo);
    await refresh();
    return result;
  }

  /// Rebuild listeners (e.g. after a profile change).
  void bump() => notifyListeners();

  void toggleLocale() {
    locale = locale.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar');
    _prefs?.setString(_kLang, locale.languageCode);
    notifyListeners();
  }

  void setLocale(String lang) {
    locale = Locale(lang);
    _prefs?.setString(_kLang, lang);
    notifyListeners();
  }

  final _memPrefs = <String, bool>{};

  /// On/off settings (notifications, sounds, vibration...). Defaults to on.
  bool pref(String key, {bool def = true}) =>
      _prefs?.getBool('pref_$key') ?? _memPrefs[key] ?? def;

  Future<void> setPref(String key, bool value) async {
    _memPrefs[key] = value;
    await _prefs?.setBool('pref_$key', value);
    notifyListeners();
  }

  /// Shows the welcome tour again (from Settings).
  Future<void> replayOnboarding() async {
    seenOnboarding = false;
    await _prefs?.setBool(_kOnboarding, false);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    seenOnboarding = true;
    await _prefs?.setBool(_kOnboarding, true);
    notifyListeners();
  }
}

/// Makes [AppState] reachable from any widget below it.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
