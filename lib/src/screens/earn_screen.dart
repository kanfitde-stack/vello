import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'home_screen.dart' show TaskRow;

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
            tabs: [Tab(text: s.t('surveys')), Tab(text: s.t('offers'))],
          ),
        ),
        body: const TabBarView(children: [
          _TaskList(surveys: true),
          _TaskList(surveys: false),
        ]),
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({required this.surveys});
  final bool surveys;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    return FutureBuilder<List<EarnTask>>(
      future: app.repo.earnTasks(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: VelloColors.pink));
        final tasks = snap.data!.where((t) => t.isSurvey == surveys).toList();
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
            SnackBar(content: Text('+${task.coins} ${S.of(context).t('coins')}')));
      }
    }
    // TODO: open the provider's offerwall for this task.
  }
}
