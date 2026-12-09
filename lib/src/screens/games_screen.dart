import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/games_catalog.dart';
import '../l10n/strings.dart';
import '../theme.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('games'))),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: gamesCatalog.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final g = gamesCatalog[i];
          final playable = g.route != null;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                GradientIcon(g.icon, colors: g.colors, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t(g.titleKey),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(s.t(g.descKey),
                        style: const TextStyle(color: VelloColors.muted, fontSize: 12)),
                    const SizedBox(height: 6),
                    if (playable)
                      FittedBox(child: Row(children: [
                        Text('${s.t('upTo')} ', style: const TextStyle(fontSize: 12)),
                        CoinAmount(Economy.maxCoinsPerRound, size: 12),
                        Text(' / ${s.t('round')}', style: const TextStyle(fontSize: 12)),
                      ])),
                  ]),
                ),
                playable
                    ? FilledButton(
                        onPressed: () => context.push(g.route!),
                        child: Text(s.t('play')))
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: VelloColors.cardHigh,
                            borderRadius: BorderRadius.circular(10)),
                        child: Text(s.t('comingSoon'),
                            style: const TextStyle(color: VelloColors.muted, fontSize: 12)),
                      ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
