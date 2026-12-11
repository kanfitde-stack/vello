import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../icons.dart';

import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Small coloured pill with the player's level name.
class TierBadge extends StatelessWidget {
  const TierBadge(this.tier, {super.key, this.small = false});
  final PlayerTier tier;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = Color(tier.color);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 6 : 10,
        vertical: small ? 1 : 3,
      ),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Text(
        S.of(context).t(tier.key),
        style: TextStyle(
          color: c,
          fontSize: small ? 10 : 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Level card for the profile: badge, progress bar, coins to the next level.
class TierCard extends StatelessWidget {
  const TierCard({super.key, required this.earned});
  final int earned;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final tier = tierFor(earned);
    final next = nextTier(earned);
    final progress = next == null
        ? 1.0
        : (earned - tier.minCoins) / (next.minCoins - tier.minCoins);
    return Container(
      key: const Key('tier_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(VIcons.crownFill, color: Color(tier.color), size: 26),
              const SizedBox(width: 8),
              Text(
                s.t('level'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(width: 8),
              TierBadge(tier),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              color: Color(tier.color),
              backgroundColor: VelloColors.cardHigh,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            next == null
                ? s.t('maxTier')
                : s
                      .t('toNextTier')
                      .replaceAll('{n}', formatCoins(next.minCoins - earned))
                      .replaceAll('{tier}', s.t(next.key)),
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  /// week, all or friends.
  String _mode = 'week';

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.t(switch (_mode) {
            'all' => 'allTimeTitle',
            'friends' => 'friendsTitle',
            _ => 'leaderboardTitle',
          }),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                for (final (i, (mode, key, label)) in [
                  ('week', 'lb_week', s.t('thisWeek')),
                  ('all', 'lb_all', s.t('allTime')),
                  ('friends', 'lb_friends', s.t('friendsTab')),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ChoiceChip(
                    key: Key(key),
                    label: Text(label),
                    selected: _mode == mode,
                    showCheckmark: false,
                    selectedColor: VelloColors.text,
                    labelStyle: TextStyle(
                      color: _mode == mode ? VelloColors.bg : VelloColors.text,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _mode = mode),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      body: FutureBuilder<List<LeaderRow>>(
        key: ValueKey(_mode),
        future: switch (_mode) {
          'all' => app.repo.allTimeLeaderboard(),
          'friends' => app.repo.friendsLeaderboard(),
          _ => app.repo.weeklyLeaderboard(),
        },
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(s.error(snap.error!)));
          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: VelloColors.pink),
            );
          }
          final rows = snap.data!;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  s.t(switch (_mode) {
                    'all' => 'allTimeSub',
                    'friends' => 'friendsSub',
                    _ => 'leaderboardSub',
                  }),
                  style: TextStyle(color: VelloColors.muted, fontSize: 13),
                ),
              ),
              if (_mode == 'week') ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(VIcons.timerFill, size: 16, color: VelloColors.pink),
                      const SizedBox(width: 6),
                      Text(
                        s
                            .t('resetsIn')
                            .replaceAll(
                              '{t}',
                              shortDuration(weekResetIn(DateTime.now()), s.t),
                            ),
                        key: const Key('lb_reset'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const _PrizesCard(),
                const SizedBox(height: 12),
              ],
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(s.t('noLeaders'), textAlign: TextAlign.center),
                )
              else ...[
                _ChaseCard(rows),
                _Podium(rows.take(3).toList()),
                const SizedBox(height: 8),
                for (final r in rows.skip(3)) _RowTile(r),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium(this.top);
  final List<LeaderRow> top;

  @override
  Widget build(BuildContext context) {
    // Visual order: 2nd, 1st, 3rd.
    final order = [
      if (top.length > 1) top[1],
      top[0],
      if (top.length > 2) top[2],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [for (final r in order) Expanded(child: _PodiumSpot(r))],
        ),
      ),
    );
  }
}

class _PodiumSpot extends StatelessWidget {
  const _PodiumSpot(this.r);
  final LeaderRow r;

  static const _medal = {1: 0xFFFFC83D, 2: 0xFFB8C2CC, 3: 0xFFC0773A};

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final first = r.rank == 1;
    final size = first ? 84.0 : 66.0;
    final c = Color(_medal[r.rank] ?? 0xFF8E8E93);
    return Column(
      children: [
        if (first) Icon(VIcons.trophyFill, color: c, size: 28),
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c, width: 3),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: VelloColors.cardHigh,
            ),
            child: Text(
              r.handle.characters.first.toUpperCase(),
              style: TextStyle(
                fontSize: size * 0.36,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          r.isMe ? s.t('you') : '@${r.handle}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: r.isMe ? VelloColors.pink : null,
          ),
        ),
        const SizedBox(height: 2),
        CoinAmount(r.coins, size: 13),
        const SizedBox(height: 8),
        Container(
          height: first ? 64 : (r.rank == 2 ? 44 : 30),
          margin: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: VelloColors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            border: Border(top: BorderSide(color: c, width: 3)),
          ),
          child: Text(
            '${r.rank}',
            style: TextStyle(
              color: c,
              fontWeight: FontWeight.w900,
              fontSize: 20,
            ),
          ),
        ),
      ],
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile(this.r);
  final LeaderRow r;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return InkWell(
      key: Key('row_${r.handle}'),
      onTap: () => showPlayerCard(context, r.handle),
      child: Container(
        key: r.isMe ? const Key('leader_me') : null,
        color: r.isMe ? VelloColors.pink.withValues(alpha: 0.10) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(
                '${r.rank}',
                style: TextStyle(
                  color: VelloColors.muted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            CircleAvatar(
              radius: 18,
              backgroundColor: VelloColors.cardHigh,
              child: Text(
                r.handle.characters.first.toUpperCase(),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: VelloColors.text,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      r.isMe ? s.t('you') : '‎@${r.handle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: r.isMe ? VelloColors.pink : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TierBadge(tierFor(r.totalEarned), small: true),
                ],
              ),
            ),
            CoinAmount(r.coins, size: 14),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with a player's public card.
Future<void> showPlayerCard(BuildContext context, String handle) {
  final s = S.of(context);
  final repo = AppScope.of(context).repo;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: VelloColors.card,
    builder: (c) => SafeArea(
      child: FutureBuilder<PlayerCard?>(
        future: repo.playerCard(handle).catchError((_) => null),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 220,
              child: Center(
                child: CircularProgressIndicator(color: VelloColors.pink),
              ),
            );
          }
          final p = snap.data;
          if (p == null) {
            return SizedBox(
              height: 160,
              child: Center(child: Text(s.t('playerNotFound'))),
            );
          }
          final tier = tierFor(p.totalEarned);
          final since = p.joinedAt == null
              ? null
              : DateFormat.yMMM(s.lang).format(p.joinedAt!.toLocal());
          Widget stat(String key, String value) => Expanded(
            child: Column(
              children: [
                Text(
                  value,
                  key: Key('card_$key'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.t(key),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: VelloColors.muted, fontSize: 12),
                ),
              ],
            ),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              key: const Key('player_card'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Color(tier.color), width: 2),
                  ),
                  child: Avatar(p.avatar, size: 64),
                ),
                const SizedBox(height: 10),
                Text(
                  p.isMe ? s.t('you') : '\u200e@${p.handle}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                TierBadge(tier),
                if (since != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    s.t('memberSince').replaceAll('{d}', since),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    stat('cardEarned', formatCoins(p.totalEarned)),
                    stat('gamesPlayed', '${p.games}'),
                    stat('achievements', '${p.achievements}'),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// The three weekly prizes, paid automatically every Monday.
class _PrizesCard extends StatelessWidget {
  const _PrizesCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const prizes = [(1000, 0xFFFFC53D), (500, 0xFFC0C6D0), (250, 0xFFD08A4E)];
    return Container(
      key: const Key('weekly_prizes'),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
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
              const Icon(VIcons.trophyFill, color: VelloColors.gold, size: 22),
              const SizedBox(width: 8),
              Text(
                s.t('weeklyPrizes'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            s.t('weeklyPrizesSub'),
            style: TextStyle(color: VelloColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < prizes.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: VelloColors.cardHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '#${i + 1}',
                          style: TextStyle(
                            color: Color(prizes[i].$2),
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        CoinAmount(prizes[i].$1, size: 14),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Your place and how far the next player is: "340 coins to pass @mira22".
class _ChaseCard extends StatelessWidget {
  const _ChaseCard(this.rows);
  final List<LeaderRow> rows;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final i = rows.indexWhere((r) => r.isMe);
    if (i < 0) return const SizedBox.shrink();
    final me = rows[i];
    final above = i > 0 ? rows[i - 1] : null;
    final text = above == null
        ? s.t('chaseTop')
        : s
              .t('chaseNext')
              .replaceAll('{n}', formatCoins(above.coins - me.coins + 1))
              .replaceAll('{h}', '‎@${above.handle}');
    return Container(
      key: const Key('chase'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: VelloColors.pink.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(
            '#${me.rank}',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: VelloColors.pink,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
