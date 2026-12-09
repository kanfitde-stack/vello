import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'games/tap_rush_screen.dart';
import 'screens/earn_screen.dart';
import 'screens/games_screen.dart';
import 'screens/home_screen.dart';
import 'screens/shell.dart';
import 'screens/wallet_screen.dart';
import 'screens/withdraw_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

class VelloApp extends StatefulWidget {
  const VelloApp({super.key, required this.state});
  final AppState state;

  @override
  State<VelloApp> createState() => _VelloAppState();
}

class _VelloAppState extends State<VelloApp> {
  late final GoRouter _router = GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Shell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/games', builder: (_, _) => const GamesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/earn', builder: (_, _) => const EarnScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/wallet', builder: (_, _) => const WalletScreen()),
          ]),
        ],
      ),
      GoRoute(path: '/play/tap-rush', builder: (_, _) => const TapRushScreen()),
      GoRoute(path: '/withdraw', builder: (_, _) => const WithdrawScreen()),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) => MaterialApp.router(
          title: 'Vello',
          debugShowCheckedModeBanner: false,
          theme: velloTheme(),
          locale: widget.state.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
        ),
      ),
    );
  }
}
