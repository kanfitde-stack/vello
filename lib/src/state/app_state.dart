import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/rewards_repository.dart';

/// App-wide state: balance, history and withdrawals, refreshed from the
/// repository after every action.
class AppState extends ChangeNotifier {
  AppState(this.repo);

  final RewardsRepository repo;

  int balance = 0;
  List<LedgerEntry> history = const [];
  List<Withdrawal> withdrawals = const [];
  Locale locale = const Locale('ar');

  Future<void> refresh() async {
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

  void toggleLocale() {
    locale = locale.languageCode == 'ar' ? const Locale('en') : const Locale('ar');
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
