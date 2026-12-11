import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/economy.dart';
import '../data/games_catalog.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../version.dart';
import 'boost_banner.dart';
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
              const _Greeting(),
              const _Notice(),
              if (app.updateAvailable)
                Container(
                  key: const Key('update_banner'),
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: VelloColors.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        VIcons.rocketFill,
                        color: VelloColors.cyan,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.t('updateAvailable'),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              const BoostBanner(),
              const _StreakRisk(),
              const _PlayAgain(),
              const _WhatsNew(),
              const _YesterdayRecap(),
              const _WeekRank(),
              const _InviteNudge(),
              // Stories row: daily bonus + games.
              SizedBox(
                height: 98,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    FutureBuilder<DailyStatus>(
                      key: ValueKey(app.balance),
                      future: app.repo.dailyStatus(),
                      builder: (context, snap) => StoryCircle(
                        key: const Key('story_daily'),
                        icon: VIcons.giftFill,
                        color: VelloColors.pink,
                        label: s.t('dailyBonus'),
                        // Ring only while today's bonus is waiting.
                        active: !(snap.data?.claimedToday ?? false),
                        onTap: () => _claimDaily(context),
                      ),
                    ),
                    const _SpinStory(),
                    FutureBuilder<List<Achievement>>(
                      key: ValueKey('ach_${app.balance}'),
                      future: app.repo.achievements().catchError(
                        (_) => <Achievement>[],
                      ),
                      builder: (context, snap) {
                        final ready = (snap.data ?? const <Achievement>[])
                            .where((a) => a.ready)
                            .length;
                        return StoryCircle(
                          key: const Key('story_achievements'),
                          icon: VIcons.medalFill,
                          color: const Color(0xFFC98A00),
                          label: s.t('achievements'),
                          active: ready > 0,
                          badge: ready,
                          onTap: () => context.push('/achievements'),
                        );
                      },
                    ),
                    StoryCircle(
                      key: const Key('story_leaders'),
                      icon: VIcons.trophyFill,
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
                    style: TextStyle(color: VelloColors.muted, fontSize: 11),
                  ),
                ),
              const Divider(),
              const _DailyCheckIn(),
              const _Missions(),
              const _WeeklyCard(),
              const Divider(),
              const _ContinueOffers(),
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

/// Invite nudge for players who haven't invited anyone yet.
class _InviteNudge extends StatelessWidget {
  const _InviteNudge();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    if (app.balance <= 0) return const SizedBox.shrink();
    return FutureBuilder<List<Invite>>(
      future: app.repo.invites().catchError((_) => <Invite>[]),
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isNotEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Material(
            color: VelloColors.card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const Key('invite_nudge'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.go('/profile'),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      VIcons.usersThreeFill,
                      color: VelloColors.cyan,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('inviteNudge'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? VIcons.caretLeftBold
                          : VIcons.caretRightBold,
                      size: 16,
                      color: VelloColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Where the player stands on this week's board, one tap from it.
class _WeekRank extends StatelessWidget {
  const _WeekRank();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<LeaderRow>>(
      key: ValueKey(app.balance),
      future: app.repo.weeklyLeaderboard().catchError((_) => <LeaderRow>[]),
      builder: (context, snap) {
        final me = (snap.data ?? const <LeaderRow>[])
            .where((r) => r.isMe)
            .firstOrNull;
        if (me == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Material(
            color: VelloColors.card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const Key('week_rank'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/leaderboard'),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(VIcons.trophyFill, color: VelloColors.gold, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('weekRankHome').replaceAll('{r}', '${me.rank}'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    CoinAmount(me.coins, size: 14, weight: FontWeight.w800),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Morning recap: what yesterday earned. Closes for the rest of the day.
/// What changed in this version, once after an update. Points at real
/// places in the app; closes for good with the x.
class _WhatsNew extends StatelessWidget {
  const _WhatsNew();

  static const items = [
    (VIcons.eyeFill, 'wn_odd_one', '/play/odd-one'),
    (VIcons.fireFill, 'wn_calendar', '/profile'),
    (VIcons.speakerHigh, 'wn_sounds', '/settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    if (!app.showWhatsNew) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        key: const Key('whats_new'),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 8),
        decoration: BoxDecoration(
          color: VelloColors.card,
          borderRadius: BorderRadius.circular(12),
          border: BorderDirectional(
            start: BorderSide(color: VelloColors.pink, width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.t('whatsNew').replaceAll('{v}', appVersion),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  key: const Key('whats_new_close'),
                  tooltip: s.t('close'),
                  onPressed: app.dismissWhatsNew,
                  icon: Icon(VIcons.x, size: 18, color: VelloColors.muted),
                ),
              ],
            ),
            for (final (icon, key, route) in items)
              InkWell(
                key: Key(key),
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  app.dismissWhatsNew();
                  route == '/profile' ? context.go(route) : context.push(route);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(icon, size: 18, color: VelloColors.pink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.t(key),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _YesterdayRecap extends StatelessWidget {
  const _YesterdayRecap();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final coins = coinsYesterday(app.history, now);
    if (coins <= 0 || app.recapSeen == today) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        key: const Key('recap'),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
        decoration: BoxDecoration(
          color: VelloColors.card,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('recapTitle'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  CoinAmount(coins, size: 20, weight: FontWeight.w900),
                ],
              ),
            ),
            Text(
              s.t('recapBeatIt'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            IconButton(
              key: const Key('recap_close'),
              tooltip: s.t('close'),
              onPressed: () => app.dismissRecap(today),
              icon: Icon(VIcons.x, size: 18, color: VelloColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tap back into the game played last.
class _PlayAgain extends StatelessWidget {
  const _PlayAgain();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final id = app.lastGame;
    final g = gamesCatalog.where((x) => x.id == id).firstOrNull;
    if (g == null || g.route == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('play_again_home'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push(g.route!),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            child: Row(
              children: [
                AppIcon(g.icon, color: g.color, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.t('playAgainGame').replaceAll('{g}', s.t(g.titleKey)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(VIcons.playFill, color: g.color, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Evening nudge: the streak ends soon and today's bonus isn't claimed.
class _StreakRisk extends StatelessWidget {
  const _StreakRisk();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<DailyStatus>(
      key: ValueKey(app.balance),
      future: app.repo.dailyStatus(),
      builder: (context, snap) {
        final st = snap.data;
        if (st == null) return const SizedBox.shrink();
        final hours = streakHoursLeft(
          st,
          DateTime.now(),
          localDay: app.repo is DemoRewardsRepository,
        );
        if (hours == null) return const SizedBox.shrink();
        return Container(
          key: const Key('streak_risk'),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: VelloColors.pink.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(VIcons.fireFill, color: VelloColors.pink, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s
                      .t('streakRisk')
                      .replaceAll('{n}', '${st.streak}')
                      .replaceAll('{h}', '$hours'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                key: const Key('streak_claim'),
                onPressed: () => HomeScreen._claimDaily(context),
                child: Text(s.t('claimNow')),
              ),
            ],
          ),
        );
      },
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
              child: app.hideBalance
                  ? const Text(
                      '•••',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    )
                  : CoinAmount(app.balance, size: 14, weight: FontWeight.w800),
            ),
          ),
          IconButton(
            key: const Key('open_notifications'),
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: app.unreadNotifs > 0,
              backgroundColor: VelloColors.pink,
              label: Text('${app.unreadNotifs}'),
              child: const Icon(VIcons.bell),
            ),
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
    final app = AppScope.of(context);
    final brand = app.goalBrand;
    final usd = app.goalUsd;
    final goalLabel = brand == null || usd == null
        ? null
        : '${rewardOptions.firstWhere((o) => o.brand == brand, orElse: () => rewardOptions.first).label} \$$usd';
    final target = usd == null
        ? Economy.minWithdrawCoins
        : usd * Economy.coinsPerUsd;
    final toNext = coins >= target ? 0 : target - coins;
    final progress = (coins / target).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                s.t('balance'),
                style: TextStyle(color: VelloColors.muted, fontSize: 13),
              ),
              const SizedBox(width: 4),
              InkResponse(
                key: const Key('hide_balance'),
                radius: 18,
                onTap: app.toggleHideBalance,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    app.hideBalance ? VIcons.eyeSlash : VIcons.eye,
                    size: 16,
                    color: VelloColors.muted,
                    semanticLabel: s.t(
                      app.hideBalance ? 'showBalance' : 'hideBalance',
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          if (app.hideBalance)
            const Text(
              '••••••',
              key: Key('balance_hidden'),
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            )
          else
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                // Counts up (or down) to the new balance.
                TweenAnimationBuilder<int>(
                  tween: IntTween(end: coins),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) =>
                      CoinAmount(v, size: 34, weight: FontWeight.w900),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '≈ \$${Economy.coinsToUsd(coins).toStringAsFixed(2)}',
                    style: TextStyle(color: VelloColors.muted, fontSize: 15),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 4,
                backgroundColor: VelloColors.cardHigh,
                valueColor: AlwaysStoppedAnimation(VelloColors.cyan),
              ),
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            key: const Key('goal_pick'),
            onTap: () => _pickGoal(context),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    goalLabel == null
                        ? (toNext == 0
                              ? s.t('canWithdraw')
                              : s
                                    .t('toFirstWithdraw')
                                    .replaceAll('{n}', formatCoins(toNext)))
                        : (toNext == 0
                              ? s.t('goalReady')
                              : s
                                    .t('goalLeft')
                                    .replaceAll('{n}', formatCoins(toNext))
                                    .replaceAll('{goal}', goalLabel)),
                    key: const Key('goal_text'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                ),
                Text(
                  goalLabel == null ? s.t('pickGoal') : s.t('goal'),
                  style: const TextStyle(
                    color: VelloColors.pink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (toNext > 0) _GoalEta(toNext),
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

  static Future<void> _pickGoal(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    var brand = app.goalBrand ?? rewardOptions.first.brand;
    var usd = app.goalUsd ?? rewardAmountsUsd.first;
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: VelloColors.card,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('pickGoal'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final o in rewardOptions)
                      ChoiceChip(
                        key: Key('goal_brand_${o.brand}'),
                        label: Text(o.label),
                        selected: brand == o.brand,
                        selectedColor: VelloColors.pink,
                        labelStyle: TextStyle(
                          color: brand == o.brand
                              ? Colors.white
                              : VelloColors.text,
                        ),
                        onSelected: (_) => set(() => brand = o.brand),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final a in rewardAmountsUsd)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            key: Key('goal_usd_$a'),
                            label: SizedBox(
                              width: double.infinity,
                              child: Text('\$$a', textAlign: TextAlign.center),
                            ),
                            selected: usd == a,
                            selectedColor: VelloColors.pink,
                            labelStyle: TextStyle(
                              color: usd == a ? Colors.white : VelloColors.text,
                            ),
                            onSelected: (_) => set(() => usd = a),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('goal_save'),
                    onPressed: () {
                      app.setGoal(brand, usd);
                      Navigator.pop(c);
                    },
                    child: Text(s.t('save')),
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

/// "Next bonus in 05:12:33", counting down to the daily reset (midnight
/// UTC on the server; local midnight in demo mode).
class ResetCountdown extends StatefulWidget {
  const ResetCountdown({super.key, this.localDay = false});
  final bool localDay;

  @override
  State<ResetCountdown> createState() => _ResetCountdownState();
}

class _ResetCountdownState extends State<ResetCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.localDay ? DateTime.now() : DateTime.now().toUtc();
    final next = widget.localDay
        ? DateTime(now.year, now.month, now.day + 1)
        : DateTime.utc(now.year, now.month, now.day + 1);
    final left = next.difference(now);
    String two(int n) => n.toString().padLeft(2, '0');
    final t =
        '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Text(
      S.of(context).t('nextBonusIn').replaceAll('{t}', t),
      key: const Key('reset_countdown'),
      style: TextStyle(
        color: VelloColors.muted,
        fontSize: 12,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _DailyCheckIn extends StatelessWidget {
  const _DailyCheckIn();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<DailyStatus>(
      key: ValueKey(app.balance),
      future: app.repo.dailyStatus(),
      builder: (context, snap) {
        final st =
            snap.data ?? const DailyStatus(streak: 0, claimedToday: false);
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
                        if (st.claimedToday)
                          ResetCountdown(
                            localDay: app.repo is DemoRewardsRepository,
                          )
                        else
                          Text(
                            st.streak > 0
                                ? s
                                      .t('streakDays')
                                      .replaceAll('{n}', '${st.streak}')
                                : s.t('dailyHint'),
                            style: TextStyle(
                              color: VelloColors.muted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  FilledButton(
                    key: const Key('daily_claim'),
                    onPressed: st.claimedToday
                        ? null
                        : () => HomeScreen._claimDaily(context),
                    child: Text(st.claimedToday ? s.t('done') : s.t('claim')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(7, (i) {
                  final day = i + 1;
                  final done = day <= st.streak;
                  final isToday = day == st.today && !st.claimedToday;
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
                          color: isToday
                              ? VelloColors.pink
                              : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        children: [
                          FittedBox(
                            child: Text(
                              '${s.t('day')} $day',
                              style: TextStyle(
                                fontSize: 10,
                                color: VelloColors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          done
                              ? const Icon(
                                  VIcons.checkBold,
                                  size: 18,
                                  color: VelloColors.pink,
                                )
                              : const CoinIcon(size: 18),
                          const SizedBox(height: 2),
                          Text(
                            '${Economy.dailyCoinsForDay(day)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: done
                                  ? VelloColors.muted
                                  : VelloColors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Missions extends StatelessWidget {
  const _Missions();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<Mission>>(
      key: ValueKey(app.balance),
      future: app.repo.missions(),
      builder: (context, snap) {
        final list = snap.data ?? const <Mission>[];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('missions'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                s.t('missionsSub'),
                style: TextStyle(color: VelloColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              for (final m in list) _MissionRow(m),
              _AllMissionsBonus(done: list.every((m) => m.claimed)),
            ],
          ),
        );
      },
    );
  }
}

/// "Finish all 3: +20". Turns into a tick once collected.
class _AllMissionsBonus extends StatelessWidget {
  const _AllMissionsBonus({required this.done});
  final bool done;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      key: const Key('missions_all'),
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(
            done ? VIcons.checkCircleFill : VIcons.giftFill,
            size: 18,
            color: done ? VelloColors.green : VelloColors.gold,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              s
                  .t(done ? 'missionsAllDone' : 'missionsAll')
                  .replaceAll('{n}', '${Economy.allMissionsBonus}'),
              style: TextStyle(
                color: done ? VelloColors.green : VelloColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionRow extends StatelessWidget {
  const _MissionRow(this.m);
  final Mission m;

  static const _icons = {
    'play_3': VIcons.gameControllerFill,
    'ads_2': VIcons.playCircle,
    'earn_100': VIcons.trendUpBold,
  };

  Future<void> _claim(BuildContext context) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final got = await AppScope.of(context).run((r) => r.claimMission(m.id));
    if (got > 0) {
      messenger.showSnackBar(SnackBar(content: Text('+$got ${s.t('coins')}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final shown = m.progress > m.goal ? m.goal : m.progress;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            _icons[m.id] ?? VIcons.flagFill,
            color: m.claimed ? VelloColors.muted : VelloColors.cyan,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('mission_${m.id}'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: m.claimed ? VelloColors.muted : null,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: shown / m.goal,
                          minHeight: 5,
                          color: VelloColors.cyan,
                          backgroundColor: VelloColors.cardHigh,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$shown/${m.goal}',
                      style: TextStyle(color: VelloColors.muted, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (m.claimed)
            Icon(VIcons.checkCircleFill, color: VelloColors.green)
          else if (m.ready)
            FilledButton(
              key: Key('mission_${m.id}'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: VelloColors.pink,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _claim(context),
              child: Text('+${m.coins}'),
            )
          else
            CoinAmount(m.coins, size: 13),
        ],
      ),
    );
  }
}

class GamePoster extends StatelessWidget {
  const GamePoster({
    super.key,
    required this.game,
    this.width = 140,
    this.best,
  });
  final GameInfo game;
  final double width;

  /// The player's best score, shown as a small tag when known.
  final int? best;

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
        // Posters are always on a saturated colour: white type in both themes.
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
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
                    if (playable && game.isNew)
                      Container(
                        key: Key('new_${game.id}'),
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          s.t('newTag'),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    if (playable && game.id == gameOfDay(DateTime.now()))
                      Container(
                        key: Key('gotd_${game.id}'),
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${s.t('gameOfDay')} +$gameOfDayBonus',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    if (best != null)
                      Container(
                        key: Key('best_${game.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${s.t('best')} $best',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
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
              style: TextStyle(color: VelloColors.muted),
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
              child: GameOfferCard(
                offer: offers[i],
                bannerHeight: 132,
                showProgress: false,
              ),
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
                  ? VIcons.clipboardTextFill
                  : VIcons.gameControllerFill,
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
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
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

/// Lucky spin in the stories row: ringed while today's spin is unused.
class _SpinStory extends StatelessWidget {
  const _SpinStory();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return FutureBuilder<bool>(
      key: ValueKey(app.balance),
      future: app.repo.spinAvailable(),
      builder: (context, snap) => StoryCircle(
        key: const Key('story_spin'),
        icon: VIcons.pokerChipFill,
        color: const Color(0xFF6C3BFF),
        label: S.of(context).t('luckySpin'),
        active: snap.data ?? true,
        onTap: () => context.push('/spin'),
      ),
    );
  }
}

/// Offers the player started but has not finished: next goal and its coins.
class _ContinueOffers extends StatelessWidget {
  const _ContinueOffers();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<GameOffer>>(
      key: ValueKey(app.balance),
      future: app.repo.gameOffers(),
      builder: (context, snap) {
        final open = (snap.data ?? const <GameOffer>[])
            .where((o) => o.doneSteps > 0 && !o.finished)
            .toList();
        if (open.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(s.t('continueOffer')),
            for (final o in open)
              InkWell(
                key: Key('continue_${o.id}'),
                onTap: () => context.push('/offer/${o.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      GameTile(o, size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              stepText(s, o.steps[o.doneSteps]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: VelloColors.muted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: o.doneSteps / o.steps.length,
                                minHeight: 4,
                                color: VelloColors.pink,
                                backgroundColor: VelloColors.cardHigh,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      CoinPill(o.steps[o.doneSteps].coins),
                    ],
                  ),
                ),
              ),
            const Divider(),
          ],
        );
      },
    );
  }
}

/// This week's challenge: rounds so far, then a claim button.
class _WeeklyCard extends StatelessWidget {
  const _WeeklyCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<WeeklyChallenge>(
      key: ValueKey(app.balance),
      future: app.repo.weeklyChallenge(),
      builder: (context, snap) {
        final c = snap.data;
        if (c == null) return const SizedBox.shrink();
        final left = c.endsAt.difference(DateTime.now());
        final done = c.rounds.clamp(0, c.goal);
        return Container(
          key: const Key('weekly_card'),
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: c.ready ? VelloColors.pink : VelloColors.line,
              width: c.ready ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.t('weeklyChallenge'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  CoinPill(c.reward),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                s
                    .t('weeklyChallengeSub')
                    .replaceAll('{n}', '${c.goal}')
                    .replaceAll('{d}', '${left.inDays}'),
                style: TextStyle(color: VelloColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: done / c.goal,
                        minHeight: 8,
                        color: VelloColors.pink,
                        backgroundColor: VelloColors.cardHigh,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$done/${c.goal}',
                    key: const Key('weekly_progress'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              if (c.ready || c.claimed) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('weekly_claim'),
                    onPressed: c.claimed
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            try {
                              final got = await app.run(
                                (r) => r.claimWeeklyChallenge(),
                              );
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('+$got ${s.t('coins')}'),
                                ),
                              );
                            } catch (e) {
                              messenger.showSnackBar(
                                SnackBar(content: Text(s.error(e))),
                              );
                            }
                          },
                    child: Text(c.claimed ? s.t('claimedWeek') : s.t('claim')),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Good morning / afternoon / evening with the player's handle.
String greetingKey(int hour) => hour < 5
    ? 'goodEvening'
    : hour < 12
    ? 'goodMorning'
    : hour < 18
    ? 'goodAfternoon'
    : 'goodEvening';

class _Greeting extends StatelessWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<Profile>(
      future: app.repo.profile(),
      builder: (context, snap) {
        final name = snap.data?.displayName;
        final hello = s.t(greetingKey(DateTime.now().hour));
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
            name == null ? hello : '$hello \u200E@${name.toLowerCase()}',
            key: const Key('greeting'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        );
      },
    );
  }
}

/// The owner's notice for everyone (maintenance, events). Can be hidden
/// until the text changes.
class _Notice extends StatefulWidget {
  const _Notice();

  @override
  State<_Notice> createState() => _NoticeState();
}

class _NoticeState extends State<_Notice> {
  String? _hidden;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final text = (app.config['notice'] ?? '').trim();
    if (text.isEmpty || text == _hidden) return const SizedBox.shrink();
    return Container(
      key: const Key('notice'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
      decoration: BoxDecoration(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: VelloColors.cyan),
      ),
      child: Row(
        children: [
          Icon(VIcons.bell, color: VelloColors.cyan, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
          IconButton(
            key: const Key('notice_close'),
            onPressed: () => setState(() => _hidden = text),
            icon: Icon(VIcons.xBold, size: 16, color: VelloColors.muted),
          ),
        ],
      ),
    );
  }
}

/// "~4 days at your pace" next to the goal, from the last 7 days of coins.
/// Hidden until the player has earned something this week.
class _GoalEta extends StatefulWidget {
  const _GoalEta(this.left);
  final int left;

  @override
  State<_GoalEta> createState() => _GoalEtaState();
}

class _GoalEtaState extends State<_GoalEta> {
  Future<Map<String, int>>? _future;
  int? _balance;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    if (_future == null || _balance != app.balance) {
      _balance = app.balance;
      _future = app.repo.dailyCoins().catchError((_) => <String, int>{});
    }
    return FutureBuilder<Map<String, int>>(
      future: _future,
      builder: (context, snap) {
        final days = snap.data == null
            ? null
            : daysToGoal(widget.left, snap.data!, DateTime.now());
        if (days == null || days <= 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            days == 1
                ? s.t('goalEtaSoon')
                : s.t('goalEta').replaceAll('{n}', '$days'),
            key: const Key('goal_eta'),
            style: TextStyle(
              color: VelloColors.cyan,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
    );
  }
}
