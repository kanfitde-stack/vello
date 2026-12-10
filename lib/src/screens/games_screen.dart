import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/games_catalog.dart';
import '../data/models.dart';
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
          const _GameOfDayCard(),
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

/// Wide card for today's featured game and its extra coins.
class _GameOfDayCard extends StatelessWidget {
  const _GameOfDayCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final id = gameOfDay(DateTime.now());
    final g = gamesCatalog.where((x) => x.id == id).firstOrNull;
    if (g == null || g.route == null) return const SizedBox.shrink();
    return GestureDetector(
      key: const Key('gotd_card'),
      onTap: () => context.push(g.route!),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: g.color,
          borderRadius: BorderRadius.circular(14),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            PositionedDirectional(
              end: -12,
              top: -14,
              child: Icon(
                g.icon,
                size: 124,
                color: Colors.white.withValues(alpha: 0.2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.t('gameOfDay')}: ${s.t(g.titleKey)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.t('gameOfDaySub').replaceAll('{n}', '$gameOfDayBonus'),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
