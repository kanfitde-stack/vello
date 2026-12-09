import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

class Shell extends StatelessWidget {
  const Shell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_rounded), label: s.t('home')),
          NavigationDestination(icon: const Icon(Icons.sports_esports_rounded), label: s.t('games')),
          NavigationDestination(icon: const Icon(Icons.task_alt_rounded), label: s.t('earn')),
          NavigationDestination(icon: const Icon(Icons.account_balance_wallet_rounded), label: s.t('wallet')),
        ],
      ),
    );
  }
}
