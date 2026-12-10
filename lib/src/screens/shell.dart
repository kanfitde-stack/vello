import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Bottom bar: flat, hairline on top, full-strength icon when selected.
/// The middle "Earn" slot is the game-controller button.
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
      (Icons.extension_outlined, Icons.extension_rounded, s.t('games')),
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
        decoration: BoxDecoration(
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
                            child: _PlayButton(
                              selected: shell.currentIndex == i,
                              onTap: () => go(i),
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

/// The centre tab: a pink game-controller key that sits a little higher than
/// the other tabs. Selected, it gets a ring in the text colour.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('nav_earn'),
      onTap: onTap,
      child: Transform.translate(
        offset: const Offset(0, -6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 60,
          height: 44,
          decoration: BoxDecoration(
            color: VelloColors.pink,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? VelloColors.text : VelloColors.bg,
              width: 2.5,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(
                Icons.sports_esports_rounded,
                size: 28,
                color: Colors.white,
              ),
              // Small gold coin on the controller: this is where coins come from.
              Positioned(
                right: 7,
                top: 5,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: VelloColors.gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: VelloColors.pink, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
