import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'games/color_match_screen.dart';
import 'games/memory_screen.dart';
import 'games/tap_rush_screen.dart';
import 'screens/earn_screen.dart';
import 'screens/games_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/shell.dart';
import 'screens/wallet_screen.dart';
import 'games/coin_catch_screen.dart';
import 'games/stack_screen.dart';
import 'games/quick_math_screen.dart';
import 'games/reaction_screen.dart';
import 'games/number_rush_screen.dart';
import 'games/odd_one_screen.dart';
import 'games/pattern_screen.dart';
import 'screens/achievements_screen.dart';
import 'screens/admin_screen.dart';
import 'screens/spin_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/offers_screen.dart';
import 'screens/settings_screens.dart';
import 'screens/withdraw_screen.dart';
import 'l10n/strings.dart';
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
    refreshListenable: widget.state,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      // Web: Supabase returns from the email link with its tokens in the URL
      // fragment, which the hash router would read as a page.
      if (state.uri.toString().contains('access_token=') ||
          state.uri.toString().contains('error_description=')) {
        return '/home';
      }
      if (!widget.state.seenOnboarding)
        return loc == '/welcome' ? null : '/welcome';
      if (widget.state.needsLogin) return loc == '/login' ? null : '/login';
      if (loc == '/login') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Shell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/games', builder: (_, _) => const GamesScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/earn', builder: (_, _) => const EarnScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/wallet', builder: (_, _) => const WalletScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: '/play/tap-rush', builder: (_, _) => const TapRushScreen()),
      GoRoute(path: '/play/memory', builder: (_, _) => const MemoryScreen()),
      GoRoute(
        path: '/play/color-match',
        builder: (_, _) => const ColorMatchScreen(),
      ),
      GoRoute(
        path: '/offer/:id',
        builder: (_, st) =>
            OfferDetailScreen(offerId: st.pathParameters['id']!),
      ),
      GoRoute(
        path: '/play/coin-catch',
        builder: (_, _) => const CoinCatchScreen(),
      ),
      GoRoute(
        path: '/leaderboard',
        builder: (_, _) => const LeaderboardScreen(),
      ),
      GoRoute(path: '/play/stack', builder: (_, _) => const StackScreen()),
      GoRoute(path: '/spin', builder: (_, _) => const SpinScreen()),
      GoRoute(
        path: '/play/quick-math',
        builder: (_, _) => const QuickMathScreen(),
      ),
      GoRoute(
        path: '/play/reaction',
        builder: (_, _) => const ReactionScreen(),
      ),
      GoRoute(
        path: '/achievements',
        builder: (_, _) => const AchievementsScreen(),
      ),
      GoRoute(path: '/admin', builder: (_, _) => const AdminScreen()),
      GoRoute(path: '/play/pattern', builder: (_, _) => const PatternScreen()),
      GoRoute(
        path: '/play/number-rush',
        builder: (_, _) => const NumberRushScreen(),
      ),
      GoRoute(path: '/play/odd-one', builder: (_, _) => const OddOneScreen()),
      GoRoute(path: '/withdraw', builder: (_, _) => const WithdrawScreen()),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(path: '/help', builder: (_, _) => const HelpScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/security', builder: (_, _) => const SecurityScreen()),
      GoRoute(
        path: '/legal/:doc',
        builder: (_, st) => LegalScreen(doc: st.pathParameters['doc']!),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final mode = widget.state.themeMode;
          final b = mode == 'light'
              ? Brightness.light
              : mode == 'dark'
              ? Brightness.dark
              : MediaQuery.platformBrightnessOf(context);
          final theme = velloTheme(b);
          if (b != _brightness) {
            final first = _brightness == null;
            _brightness = b;
            // Screens read VelloColors directly, so repaint the whole tree
            // once the palette has switched.
            if (!first) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                void mark(Element e) {
                  e.markNeedsBuild();
                  e.visitChildren(mark);
                }

                if (mounted) (context as Element).visitChildren(mark);
              });
            }
          }
          return _app(theme);
        },
      ),
    );
  }

  Brightness? _brightness;

  Widget _app(ThemeData theme) => MaterialApp.router(
    title: 'Vello',
    debugShowCheckedModeBanner: false,
    theme: theme,
    locale: widget.state.locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: _router,
    builder: (context, child) {
      final page = widget.state.updateRequired
          ? const UpdateRequiredScreen()
          : child!;
      if (!widget.state.pref('text_large', def: false)) return page;
      final mq = MediaQuery.of(context);
      return MediaQuery(
        data: mq.copyWith(
          textScaler: TextScaler.linear(
            (mq.textScaler.scale(1) * 1.15).clamp(1.0, 2.0),
          ),
        ),
        child: page,
      );
    },
  );

  @override
  void initState() {
    super.initState();
    // Dates use 0-9 like every other number in the app.
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    widget.state.loadConfig();
  }
}

/// Shown instead of the app when the server says this version is too old
/// (for example after a change to how coins are paid).
class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            key: const Key('update_required'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const VelloMark(size: 64, tile: true),
              const SizedBox(height: 24),
              Text(
                s.t('updateTitle'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.t('updateBody'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
