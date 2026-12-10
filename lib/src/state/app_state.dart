import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import '../data/ads.dart';
import '../data/auth_gateway.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';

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
  List<LedgerEntry> history = const [];
  List<Withdrawal> withdrawals = const [];
  Locale locale;
  bool seenOnboarding;

  Future<void> refresh() async {
    if (needsLogin) return;
    final results = await Future.wait([
      repo.balance(),
      repo.history(),
      repo.withdrawals(),
    ]);
    balance = results[0] as int;
    history = results[1] as List<LedgerEntry>;
    withdrawals = results[2] as List<Withdrawal>;
    notifyListeners();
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
