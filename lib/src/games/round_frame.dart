import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'challenge_button.dart';
import 'how_to.dart';

/// Shared frame for timed games: score and time on top, a thin time bar,
/// the play field, and the result card when the round is over.
class RoundFrame extends StatelessWidget {
  const RoundFrame({
    super.key,
    required this.titleKey,
    required this.score,
    required this.secondsLeft,
    required this.roundSeconds,
    required this.running,
    required this.earned,
    required this.best,
    required this.onPlayAgain,
    required this.field,
    this.scoreKey,
    this.onPause,
    this.onResume,
  });

  final String titleKey;
  final int score;
  final int secondsLeft;
  final int roundSeconds;
  final bool running;
  final int? earned;

  /// Best score before this round, if any. A higher score shows "New best".
  final int? best;
  final VoidCallback onPlayAgain;
  final Widget field;
  final Key? scoreKey;

  /// Pause/resume the clock while the rules are open.
  final VoidCallback? onPause;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final newBest = !running && earned != null && score > (best ?? 0);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t(titleKey)),
        actions: [
          HowToButton(titleKey: titleKey, onOpen: onPause, onClose: onResume),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  '${s.t('score')}: $score',
                  key: scoreKey,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${s.t('timeLeft')}: $secondsLeft',
                  style: const TextStyle(fontSize: 18),
                ),
              ],
            ),
          ),
          LinearProgressIndicator(
            value: roundSeconds == 0 ? 0 : secondsLeft / roundSeconds,
            minHeight: 2,
            backgroundColor: VelloColors.line,
            valueColor: AlwaysStoppedAnimation(VelloColors.text),
          ),
          Expanded(
            child: running
                ? field
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.t('roundOver'),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (newBest)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              s.t('newBest'),
                              key: const Key('new_best'),
                              style: const TextStyle(
                                color: VelloColors.pink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        if (earned == 0 &&
                            gameCoinsToday(
                                  AppScope.of(context).history,
                                  DateTime.now(),
                                ) >=
                                Economy.dailyGameCap)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              s.t('capReachedRound'),
                              key: const Key('cap_reached'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: VelloColors.pink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        if (earned != null) ...[
                          Text(
                            s.t('youEarned'),
                            style: TextStyle(color: VelloColors.muted),
                          ),
                          const SizedBox(height: 4),
                          CoinAmount(
                            earned!,
                            size: 30,
                            weight: FontWeight.w900,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s
                                .t('roundCap')
                                .replaceAll(
                                  '{n}',
                                  '${gameCoinsToday(AppScope.of(context).history, DateTime.now()).clamp(0, Economy.dailyGameCap)}',
                                )
                                .replaceAll('{max}', '${Economy.dailyGameCap}'),
                            key: const Key('round_cap'),
                            style: TextStyle(
                              color: VelloColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: onPlayAgain,
                          child: Text(s.t('playAgain')),
                        ),
                        const SizedBox(height: 8),
                        ChallengeButton(titleKey: titleKey, score: score),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
