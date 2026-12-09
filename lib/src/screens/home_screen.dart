import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/games_catalog.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: app.refresh,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            _TopBar(balance: app.balance),
            const SizedBox(height: 16),
            _BalanceCard(coins: app.balance),
            if (app.repo is DemoRewardsRepository)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(s.t('demoMode'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: VelloColors.muted, fontSize: 12)),
              ),
            SectionHeader(s.t('dailyBonus')),
            const _DailyStreak(),
            SectionHeader(s.t('featuredGames'),
                action: s.t('seeAll'), onAction: () => context.go('/games')),
            SizedBox(
              height: 172,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: gamesCatalog.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _GameTile(game: gamesCatalog[i]),
              ),
            ),
            SectionHeader(s.t('topOffers'),
                action: s.t('seeAll'), onAction: () => context.go('/earn')),
            const _TopOffers(),
          ]),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.balance});
  final int balance;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Row(children: [
      const CircleAvatar(
        radius: 22,
        backgroundColor: VelloColors.cardHigh,
        child: Icon(Icons.person_rounded, color: VelloColors.muted),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('hello'), style: const TextStyle(color: VelloColors.muted, fontSize: 13)),
          Text(s.t('readyToEarn'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ]),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: app.toggleLocale,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
              color: VelloColors.card, borderRadius: BorderRadius.circular(20)),
          child: Text(s.t('language'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
        ),
      ),
    ]);
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.coins});
  final int coins;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final toNext = coins >= Economy.minWithdrawCoins
        ? 0
        : Economy.minWithdrawCoins - coins;
    final progress = (coins / Economy.minWithdrawCoins).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: VelloColors.heroGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: VelloColors.violet.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(s.t('balance'), style: const TextStyle(color: Colors.white70)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12)),
            child: Text('≈ \$${Economy.coinsToUsd(coins).toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 6),
        CoinAmount(coins, size: 36, color: Colors.white),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Colors.white.withValues(alpha: 0.15),
            valueColor: const AlwaysStoppedAnimation(VelloColors.gold),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          toNext == 0
              ? s.t('canWithdraw')
              : s.t('toFirstWithdraw').replaceAll('{n}', '$toNext'),
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => context.push('/withdraw'),
            icon: const Icon(Icons.redeem_rounded),
            label: Text(s.t('withdraw')),
          ),
        ),
      ]),
    );
  }
}

class _DailyStreak extends StatefulWidget {
  const _DailyStreak();
  @override
  State<_DailyStreak> createState() => _DailyStreakState();
}

class _DailyStreakState extends State<_DailyStreak> {
  bool _claimed = false;

  Future<void> _claim() async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final got = await AppScope.of(context).run((r) => r.claimDailyBonus());
    setState(() => _claimed = true);
    messenger.showSnackBar(SnackBar(
        content: Text(got > 0 ? '+$got ${s.t('coins')}' : s.t('claimed'))));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final today = DateTime.now().weekday % 7; // 0 = Sunday
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (i) {
              final isToday = i == today;
              final done = i < today || (isToday && _claimed);
              return Expanded(child: Column(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? VelloColors.gold
                        : isToday
                            ? VelloColors.violet
                            : VelloColors.cardHigh,
                  ),
                  child: Icon(done ? Icons.check_rounded : Icons.star_rounded,
                      size: 18, color: done ? VelloColors.bg : Colors.white70),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text('${s.t('day')} ${i + 1}',
                      style: const TextStyle(fontSize: 10, color: VelloColors.muted)),
                ),
              ]));
            }),
          ),
          const SizedBox(height: 14),
          Row(children: [
            CoinAmount(Economy.dailyBonus, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(s.t('dailyHint'),
                  style: const TextStyle(color: VelloColors.muted, fontSize: 12)),
            ),
            FilledButton(
              onPressed: _claimed ? null : _claim,
              child: Text(_claimed ? s.t('done') : s.t('claim')),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.game});
  final GameInfo game;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SizedBox(
      width: 140,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: game.route == null ? null : () => context.push(game.route!),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GradientIcon(game.icon, colors: game.colors),
              const Spacer(),
              Text(s.t(game.titleKey),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              game.route == null
                  ? Text(s.t('comingSoon'),
                      style: const TextStyle(color: VelloColors.muted, fontSize: 12))
                  : FittedBox(
                      child: Row(children: [
                        Text('${s.t('upTo')} ', style: const TextStyle(fontSize: 12)),
                        CoinAmount(Economy.maxCoinsPerRound, size: 12),
                      ]),
                    ),
            ]),
          ),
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
    return FutureBuilder<List<EarnTask>>(
      future: app.repo.earnTasks(),
      builder: (context, snap) {
        final tasks = (snap.data ?? const <EarnTask>[]).toList()
          ..sort((a, b) => b.coins.compareTo(a.coins));
        if (tasks.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(S.of(context).t('noTasks'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: VelloColors.muted)),
            ),
          );
        }
        return Column(
          children: [
            for (final t in tasks.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TaskCard(task: t),
              ),
          ],
        );
      },
    );
  }
}

/// Shared survey/offer row (also used by the Earn screen).
class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, this.onStart});
  final EarnTask task;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          GradientIcon(
            task.isSurvey ? Icons.quiz_rounded : Icons.rocket_launch_rounded,
            colors: task.isSurvey
                ? const [VelloColors.cyan, Color(0xFF1F8FFF)]
                : const [VelloColors.pink, Color(0xFFFF8A3D)],
            size: 46,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                  '${task.isSurvey ? s.t('survey') : s.t('offer')} · ${task.minutes} ${s.t('minutes')}',
                  style: const TextStyle(color: VelloColors.muted, fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            CoinAmount(task.coins, size: 14),
            if (onStart != null) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 32,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14)),
                  onPressed: onStart,
                  child: Text(s.t('start')),
                ),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}
