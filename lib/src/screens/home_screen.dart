import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/games_catalog.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'offers_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: VelloColors.pink,
          onRefresh: app.refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const _TopBar(),
              // Stories row: daily bonus + games.
              SizedBox(
                height: 98,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    StoryCircle(
                      icon: Icons.card_giftcard_rounded,
                      color: VelloColors.pink,
                      label: s.t('dailyBonus'),
                      onTap: () => _claimDaily(context),
                    ),
                    StoryCircle(
                      key: const Key('story_leaders'),
                      icon: Icons.emoji_events_rounded,
                      color: const Color(0xFFFF9500),
                      label: s.t('leaderboard'),
                      onTap: () => context.push('/leaderboard'),
                    ),
                    for (final g in gamesCatalog)
                      StoryCircle(
                        icon: g.icon,
                        color: g.color,
                        label: s.t(g.titleKey),
                        active: g.route != null,
                        onTap: g.route == null
                            ? null
                            : () => context.push(g.route!),
                      ),
                  ],
                ),
              ),
              const Divider(),
              _BalanceBlock(coins: app.balance),
              if (app.repo is DemoRewardsRepository)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    s.t('demoMode'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: VelloColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
              const Divider(),
              const _DailyCheckIn(),
              const Divider(),
              SectionHeader(
                s.t('playEarn'),
                action: s.t('seeAll'),
                onAction: () => context.go('/earn'),
              ),
              const _TopOffers(),
              SectionHeader(
                s.t('featuredGames'),
                action: s.t('seeAll'),
                onAction: () => context.go('/games'),
              ),
              SizedBox(
                height: 200,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: gamesCatalog.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => GamePoster(game: gamesCatalog[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _claimDaily(BuildContext context) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final got = await AppScope.of(context).run((r) => r.claimDailyBonus());
    messenger.showSnackBar(
      SnackBar(
        content: Text(got > 0 ? '+$got ${s.t('coins')}' : s.t('claimed')),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
      child: Row(
        children: [
          // The logo lockup reads left to right in both languages.
          const Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                VelloMark(size: 30),
                SizedBox(width: 6),
                Text(
                  'vello',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => context.go('/wallet'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: VelloColors.cardHigh,
                borderRadius: BorderRadius.circular(20),
              ),
              child: CoinAmount(app.balance, size: 14, weight: FontWeight.w800),
            ),
          ),
          IconButton(
            onPressed: () => context.push('/notifications'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
    );
  }
}

class _BalanceBlock extends StatelessWidget {
  const _BalanceBlock({required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final toNext = coins >= Economy.minWithdrawCoins
        ? 0
        : Economy.minWithdrawCoins - coins;
    final progress = (coins / Economy.minWithdrawCoins).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('balance'),
            style: const TextStyle(color: VelloColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            children: [
              CoinAmount(coins, size: 34, weight: FontWeight.w900),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '≈ \$${Economy.coinsToUsd(coins).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: VelloColors.muted,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: VelloColors.cardHigh,
              valueColor: const AlwaysStoppedAnimation(VelloColors.cyan),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            toNext == 0
                ? s.t('canWithdraw')
                : s.t('toFirstWithdraw').replaceAll('{n}', formatCoins(toNext)),
            style: const TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => context.push('/withdraw'),
                  child: Text(s.t('withdraw')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.go('/earn'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: Text(s.t('earnMore')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyCheckIn extends StatefulWidget {
  const _DailyCheckIn();
  @override
  State<_DailyCheckIn> createState() => _DailyCheckInState();
}

class _DailyCheckInState extends State<_DailyCheckIn> {
  bool _claimed = false;

  Future<void> _claim() async {
    await HomeScreen._claimDaily(context);
    if (mounted) setState(() => _claimed = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final today = DateTime.now().weekday % 7; // 0 = Sunday
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('dailyBonus'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      s.t('dailyHint'),
                      style: const TextStyle(
                        color: VelloColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: _claimed ? null : _claim,
                child: Text(_claimed ? s.t('done') : s.t('claim')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(7, (i) {
              final isToday = i == today;
              final done = i < today || (isToday && _claimed);
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: done
                        ? VelloColors.pink.withValues(alpha: 0.15)
                        : VelloColors.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isToday ? VelloColors.pink : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      FittedBox(
                        child: Text(
                          '${s.t('day')} ${i + 1}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: VelloColors.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      done
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: VelloColors.pink,
                            )
                          : const CoinIcon(size: 18),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Tall colored game card (like a reel thumbnail).
class GamePoster extends StatelessWidget {
  const GamePoster({super.key, required this.game, this.width = 140});
  final GameInfo game;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final playable = game.route != null;
    return GestureDetector(
      onTap: playable ? () => context.push(game.route!) : null,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: game.color,
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -10,
              child: Icon(
                game.icon,
                size: 130,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!playable)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black38,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        s.t('comingSoon'),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    s.t(game.titleKey),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (playable)
                    FittedBox(
                      child: Row(
                        children: [
                          Text(
                            '${s.t('upTo')} ',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          CoinAmount(Economy.maxCoinsPerRound, size: 12),
                        ],
                      ),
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

class _TopOffers extends StatelessWidget {
  const _TopOffers();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return FutureBuilder<List<GameOffer>>(
      key: ValueKey(app.balance),
      future: app.repo.gameOffers(),
      builder: (context, snap) {
        final offers = (snap.data ?? const <GameOffer>[]).toList()
          ..sort((a, b) => b.totalCoins.compareTo(a.totalCoins));
        if (offers.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              S.of(context).t('noOffers'),
              style: const TextStyle(color: VelloColors.muted),
            ),
          );
        }
        return SizedBox(
          height: 222,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: offers.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: 290,
              child: GameOfferCard(offer: offers[i], bannerHeight: 132),
            ),
          ),
        );
      },
    );
  }
}

/// Shared survey/offer row (also used by the Earn screen).
class TaskRow extends StatelessWidget {
  const TaskRow({super.key, required this.task, this.onStart});
  final EarnTask task;
  final VoidCallback? onStart;

  static const _offerColors = [
    Color(0xFFFF5A36),
    Color(0xFF6C3BFF),
    Color(0xFF00B37E),
    Color(0xFF1877F2),
  ];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = task.isSurvey
        ? const Color(0xFF0FB5C9)
        : _offerColors[task.id.codeUnits.fold(0, (a, b) => a + b) %
              _offerColors.length];
    return InkWell(
      onTap: onStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            AppIcon(
              task.isSurvey
                  ? Icons.ballot_rounded
                  : Icons.sports_esports_rounded,
              color: color,
              size: 52,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '${task.isSurvey ? s.t('survey') : s.t('offer')} · ${task.minutes} ${s.t('minutes')}',
                    style: const TextStyle(
                      color: VelloColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            CoinPill(task.coins, onTap: onStart),
          ],
        ),
      ),
    );
  }
}
