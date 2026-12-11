import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/games_catalog.dart';
import '../data/models.dart';
import '../icons.dart';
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
          const _DailyCapMeter(),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              key: const Key('surprise_me'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                side: BorderSide(color: VelloColors.line),
                foregroundColor: VelloColors.text,
              ),
              onPressed: () {
                final playable = [
                  for (final g in gamesCatalog)
                    if (g.route != null) g,
                ];
                final g = playable[Random().nextInt(playable.length)];
                context.push(g.route!);
              },
              icon: const Icon(VIcons.diceFiveFill, color: VelloColors.pink),
              label: Text(
                s.t('surpriseMe'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          FutureBuilder<Map<String, int>>(
            key: ValueKey(app.balance),
            future: app.repo.bestScores().catchError((_) => <String, int>{}),
            builder: (context, snap) => _grid(s, app, snap.data ?? const {}),
          ),
        ],
      ),
    );
  }

  Widget _grid(S s, AppState app, Map<String, int> bests) => GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 0.72,
    children: [
      for (final GameInfo g in favouritesFirst(gamesCatalog, app.favGames))
        Stack(
          key: ValueKey('tile_${g.id}'),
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
            PositionedDirectional(
              top: 4,
              end: 4,
              child: IconButton(
                key: Key('fav_${g.id}'),
                tooltip: s.t(app.isFavGame(g.id) ? 'unpinGame' : 'pinGame'),
                onPressed: () => app.toggleFavGame(g.id),
                icon: Icon(
                  app.isFavGame(g.id) ? VIcons.heartFill : VIcons.heart,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
    ],
  );
}

/// How many of today's game coins are used, so the daily cap never
/// surprises anyone.
class _DailyCapMeter extends StatelessWidget {
  const _DailyCapMeter();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    const cap = Economy.dailyGameCap;
    final used = gameCoinsToday(app.history, DateTime.now()).clamp(0, cap);
    final full = used >= cap;
    return Container(
      key: const Key('games_cap'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VelloColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.t('gameCoinsToday'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$used / $cap',
                key: const Key('games_cap_value'),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: VelloColors.gold,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: used / cap,
              minHeight: 6,
              backgroundColor: VelloColors.line,
              color: full ? VelloColors.pink : VelloColors.gold,
            ),
          ),
          if (full) ...[
            const SizedBox(height: 8),
            Text(
              s.t('gameCapFull'),
              key: const Key('games_cap_full'),
              style: TextStyle(color: VelloColors.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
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
