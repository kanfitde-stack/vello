import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Bottom bar: flat black, hairline on top, white when selected.
/// The middle "Earn" slot is a raised coin button.
class Shell extends StatelessWidget {
  const Shell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    void go(int i) =>
        shell.goBranch(i, initialLocation: i == shell.currentIndex);
    final items = [
      (Icons.home_outlined, Icons.home_rounded, s.t('home')),
      (
        Icons.sports_esports_outlined,
        Icons.sports_esports_rounded,
        s.t('games'),
      ),
      null,
      (
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded,
        s.t('wallet'),
      ),
      (Icons.person_outline_rounded, Icons.person_rounded, s.t('profile')),
    ];
    return Scaffold(
      body: shell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: VelloColors.bg,
          border: Border(top: BorderSide(color: VelloColors.line, width: 0.5)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: items[i] == null
                        ? Center(
                            child: GestureDetector(
                              key: const Key('nav_earn'),
                              onTap: () => go(i),
                              child: Container(
                                width: 52,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: shell.currentIndex == i
                                      ? VelloColors.pink
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 26,
                                  color: shell.currentIndex == i
                                      ? Colors.white
                                      : Colors.black,
                                ),
                              ),
                            ),
                          )
                        : _NavItem(
                            icon: shell.currentIndex == i
                                ? items[i]!.$2
                                : items[i]!.$1,
                            label: items[i]!.$3,
                            selected: shell.currentIndex == i,
                            onTap: () => go(i),
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? VelloColors.text : VelloColors.muted;
    return InkResponse(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 26),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
