import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'home_screen.dart' show TaskRow;
import 'offers_screen.dart';

/// Surveys and offers. In production each tab hosts the provider's offerwall
/// (BitLabs / CPX Research for surveys, AdGem / ayeT for offers). Coins are
/// credited by the provider's server-to-server postback, not by the app.
class EarnScreen extends StatelessWidget {
  const EarnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('earn')),
          bottom: TabBar(
            tabs: [
              Tab(text: s.t('playEarn')),
              Tab(text: s.t('surveys')),
            ],
          ),
        ),
        body: const Column(
          children: [
            WatchAdTile(),
            Divider(),
            Expanded(
              child: TabBarView(children: [GameOffersList(), _TaskList()]),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<EarnTask>>(
      future: app.repo.earnTasks(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: VelloColors.pink),
          );
        }
        final tasks = snap.data!.where((t) => t.isSurvey).toList();
        if (tasks.isEmpty) return Center(child: Text(s.t('noTasks')));
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: tasks.length,
          separatorBuilder: (_, _) => const Divider(indent: 80),
          itemBuilder: (context, i) {
            final task = tasks[i];
            return TaskRow(task: task, onStart: () => _open(context, task));
          },
        );
      },
    );
  }

  Future<void> _open(BuildContext context, EarnTask task) async {
    final app = AppScope.of(context);
    final repo = app.repo;
    if (repo is DemoRewardsRepository) {
      // Demo: pretend the provider confirmed completion.
      repo.simulatePostback(task);
      await app.refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('+${task.coins} ${S.of(context).t('coins')}')),
        );
      }
    }
    // TODO: open the provider's offerwall for this task.
  }
}

/// "Watch an ad for 5 coins" row with today's remaining count.
class WatchAdTile extends StatefulWidget {
  const WatchAdTile({super.key});
  @override
  State<WatchAdTile> createState() => _WatchAdTileState();
}

class _WatchAdTileState extends State<WatchAdTile> {
  int? _left;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final left = await AppScope.of(context).repo.adsLeftToday();
    if (mounted) setState(() => _left = left);
  }

  Future<void> _watch() async {
    final app = AppScope.of(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (kIsWeb) {
      // AdMob has no web SDK: never pretend an ad was watched.
      messenger.showSnackBar(SnackBar(content: Text(s.t('adsAppOnly'))));
      return;
    }
    setState(() => _busy = true);
    try {
      final watched = await app.ads.showRewarded(userId: app.repo.userId);
      if (watched) {
        await app.run((r) => r.afterAdWatched());
        messenger.showSnackBar(
          SnackBar(content: Text('+${Economy.coinsPerAd} ${s.t('coins')}')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final left = _left ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const AppIcon(VIcons.playFill, color: Color(0xFFFF9500), size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('watchAd'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  '${s.t('watchAdDesc').replaceAll('{n}', '${Economy.coinsPerAd}')} · '
                  '${s.t('adsLeft').replaceAll('{n}', '$left')}',
                  style: TextStyle(color: VelloColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CoinPill(
            Economy.coinsPerAd,
            key: const Key('watch_ad'),
            onTap: _busy || left <= 0 ? null : _watch,
          ),
        ],
      ),
    );
  }
}
