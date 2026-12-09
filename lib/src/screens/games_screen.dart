import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../l10n/strings.dart';
import '../theme.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('games'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const CircleAvatar(
              backgroundColor: VelloColors.gold,
              child: Icon(Icons.touch_app_rounded, color: VelloColors.violetDark),
            ),
            title: Text(s.t('tapRush'),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('tapRushDesc')),
              const SizedBox(height: 4),
              CoinAmount(Economy.maxCoinsPerRound, size: 14),
            ]),
            trailing: FilledButton(
              onPressed: () => context.push('/play/tap-rush'),
              child: Text(s.t('play')),
            ),
          ),
        ),
        // More mini-games are added here as they are built.
      ]),
    );
  }
}
