import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/games_catalog.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../theme.dart';

/// "?" in a game's top bar: opens the short rules for that game.
class HowToButton extends StatelessWidget {
  const HowToButton({
    super.key,
    required this.titleKey,
    this.onOpen,
    this.onClose,
  });

  /// The game's title key, as in [gamesCatalog].
  final String titleKey;

  /// Pause and resume the round so reading the rules costs no time.
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final game = gamesCatalog.where((g) => g.titleKey == titleKey).firstOrNull;
    if (game == null) return const SizedBox.shrink();
    return IconButton(
      key: const Key('howto'),
      tooltip: s.t('howToPlay'),
      icon: const Icon(VIcons.question),
      onPressed: () async {
        onOpen?.call();
        await showHowTo(context, game);
        onClose?.call();
      },
    );
  }
}

Future<void> showHowTo(BuildContext context, GameInfo game) {
  final s = S.of(context);
  final lines = [
    (game.icon, s.t('howto_${game.id}')),
    (
      VIcons.coinsFill,
      s.t('howtoCoins').replaceAll('{n}', '${Economy.maxCoinsPerRound}'),
    ),
    (
      VIcons.timerFill,
      s.t('howtoCap').replaceAll('{n}', '${Economy.dailyGameCap}'),
    ),
  ];
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: VelloColors.card,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          key: const Key('howto_sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: game.color,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(game.icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.t(game.titleKey),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final (icon, text) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 18, color: VelloColors.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(text, style: const TextStyle(height: 1.4)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('howto_ok'),
                onPressed: () => Navigator.pop(c),
                child: Text(s.t('gotIt')),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
