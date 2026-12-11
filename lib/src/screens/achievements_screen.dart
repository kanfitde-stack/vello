import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// One-time goals with a coin reward each.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late Future<List<Achievement>> _list;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _list = AppScope.of(context).repo.achievements();
  }

  Future<void> _claim(Achievement a) async {
    final s = S.of(context);
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final got = await app.run((r) => r.claimAchievement(a.id));
    if (got > 0) {
      messenger.showSnackBar(SnackBar(content: Text('+$got ${s.t('coins')}')));
    }
    setState(() {
      _list = app.repo.achievements();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('achievements'))),
      body: FutureBuilder<List<Achievement>>(
        future: _list,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          // Ready to claim first, then in progress, then done.
          final sorted = [...list]
            ..sort((a, b) => _rank(a).compareTo(_rank(b)));
          final unlocked = list.where((a) => a.unlocked).length;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$unlocked/${list.length}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 44,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.t('achievementsSub'),
                        style: TextStyle(color: VelloColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
              for (final a in sorted) _Row(a, onClaim: () => _claim(a)),
            ],
          );
        },
      ),
    );
  }

  static int _rank(Achievement a) => a.ready ? 0 : (a.claimed ? 2 : 1);
}

class _Row extends StatelessWidget {
  const _Row(this.a, {required this.onClaim});
  final Achievement a;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final progress = (a.progress / a.goal).clamp(0.0, 1.0);
    return Container(
      key: Key('ach_${a.id}'),
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VelloColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: a.ready ? VelloColors.pink : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: a.unlocked
                  ? VelloColors.gold.withValues(alpha: 0.18)
                  : VelloColors.cardHigh,
            ),
            child: Icon(
              achievementIcon(a.id),
              color: a.unlocked ? VelloColors.gold : VelloColors.muted,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('ach_${a.id}'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  s.t('ach_${a.id}_d'),
                  style: TextStyle(color: VelloColors.muted, fontSize: 12),
                ),
                if (a.goal > 1 && !a.unlocked) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      backgroundColor: VelloColors.cardHigh,
                      valueColor: AlwaysStoppedAnimation(VelloColors.cyan),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatCoins(a.progress)}/${formatCoins(a.goal)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: VelloColors.muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (a.ready)
            FilledButton(
              key: Key('ach_claim_${a.id}'),
              onPressed: onClaim,
              child: Text('+${a.coins}'),
            )
          else if (a.claimed)
            Icon(VIcons.checkCircleFill, color: VelloColors.green)
          else
            CoinAmount(a.coins, size: 15, weight: FontWeight.w800),
        ],
      ),
    );
  }
}

IconData achievementIcon(String id) => switch (id) {
  'first_game' || 'games_50' || 'games_100' => VIcons.gameControllerFill,
  'streak_7' => VIcons.fireFill,
  'earn_1k' || 'earn_10k' => VIcons.coinsFill,
  'first_cashout' => VIcons.giftFill,
  'invite_1' || 'invite_5' => VIcons.usersThreeFill,
  'spin_7' => VIcons.pokerChipFill,
  'weekly_1' => VIcons.trophyFill,
  'gotd_7' => VIcons.lightningFill,
  'all_games' => VIcons.gridFourFill,
  'sharp_eye' => VIcons.eyeFill,
  _ => VIcons.medalFill,
};
