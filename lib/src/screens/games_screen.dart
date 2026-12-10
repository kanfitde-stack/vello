import 'package:material_ui/material_ui.dart';

import '../data/games_catalog.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'boost_banner.dart';
import 'home_screen.dart' show GamePoster;

/// Grid of tall game posters, like a profile's reels grid.
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('games'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              s.t('gamesIntro'),
              style: TextStyle(color: VelloColors.muted, fontSize: 13),
            ),
          ),
          const BoostBanner(margin: EdgeInsets.fromLTRB(0, 0, 0, 12)),
          FutureBuilder<Map<String, int>>(
            key: ValueKey(app.balance),
            future: app.repo.bestScores().catchError((_) => <String, int>{}),
            builder: (context, snap) => _grid(s, snap.data ?? const {}),
          ),
        ],
      ),
    );
  }

  Widget _grid(S s, Map<String, int> bests) => GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 0.72,
    children: [
      for (final GameInfo g in gamesCatalog)
        Stack(
          children: [
            Positioned.fill(
              child: GamePoster(game: g, best: bests[g.id]),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 56,
              child: IgnorePointer(
                child: Text(
                  s.t(g.descKey),
                  maxLines: 3,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ),
            ),
          ],
        ),
    ],
  );
}
