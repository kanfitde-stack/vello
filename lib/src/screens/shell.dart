import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Bottom bar: flat, hairline on top, full-strength icon when selected.
/// The middle "Earn" slot is the game-controller button.
class Shell extends StatelessWidget {
  const Shell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final tier = app.levelUp;
    if (tier != null) {
      app.levelUp = null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => showLevelUp(context, tier),
      );
    }
    void go(int i) =>
        shell.goBranch(i, initialLocation: i == shell.currentIndex);
    final items = [
      (VIcons.house, VIcons.houseFill, s.t('home')),
      (VIcons.puzzlePiece, VIcons.puzzlePieceFill, s.t('games')),
      null,
      (VIcons.wallet, VIcons.walletFill, s.t('wallet')),
      (VIcons.user, VIcons.userFill, s.t('profile')),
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
                VIcons.gameControllerFill,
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

/// A short celebration when the player reaches a new level: the badge
/// pops in with a bounce in the level's colour.
Future<void> showLevelUp(BuildContext context, PlayerTier tier) {
  final s = S.of(context);
  final color = Color(tier.color);
  return showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      backgroundColor: VelloColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          key: const Key('level_up'),
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 5),
                ),
                child: Icon(VIcons.crownFill, color: color, size: 46),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.t('levelUpTitle'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              s.t('levelUpBody').replaceAll('{tier}', s.t(tier.key)),
              style: TextStyle(color: VelloColors.muted, fontSize: 15),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(c),
                child: Text(s.t('nice')),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
