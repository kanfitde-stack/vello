import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'round_frame.dart';
import 'timed_round.dart';

enum RushTap { right, cleared, wrong }

/// Number Rush rules without any UI: the numbers 1 to 16 shuffled on a 4x4
/// grid, tapped in order. +1 per right tap, +2 for clearing a grid, which
/// then reshuffles. A wrong tap scores nothing and keeps your place.
class NumberRushLogic {
  NumberRushLogic(this._rng) {
    shuffle();
  }
  final Random _rng;

  static const size = 16;
  static const clearBonus = 2;

  List<int> grid = const [];
  int next = 1;
  int cleared = 0;

  void shuffle() {
    grid = [for (var i = 1; i <= size; i++) i]..shuffle(_rng);
    next = 1;
  }

  RushTap tap(int number) {
    if (number != next) return RushTap.wrong;
    if (next == size) {
      cleared++;
      shuffle();
      return RushTap.cleared;
    }
    next++;
    return RushTap.right;
  }

  int points(RushTap t) => switch (t) {
    RushTap.right => 1,
    RushTap.cleared => 1 + clearBonus,
    RushTap.wrong => 0,
  };
}

/// Number Rush: find and tap 1, 2, 3 ... 16 as fast as you can. 40 seconds.
class NumberRushScreen extends StatefulWidget {
  const NumberRushScreen({super.key, this.random});
  final Random? random;

  static const roundSeconds = 40;

  @override
  State<NumberRushScreen> createState() => NumberRushScreenState();
}

class NumberRushScreenState extends State<NumberRushScreen>
    with TimedRound<NumberRushScreen> {
  late final NumberRushLogic logic = NumberRushLogic(widget.random ?? Random());
  int? _wrong;
  int _flashTicks = 0;

  @override
  String get gameId => 'number_rush';
  @override
  int get roundSeconds => NumberRushScreen.roundSeconds;
  @override
  Duration get tick => const Duration(milliseconds: 250);

  @override
  void onRoundStart() {
    logic
      ..cleared = 0
      ..shuffle();
    _wrong = null;
  }

  @override
  void onTick() {
    if (_flashTicks > 0 && --_flashTicks == 0) _wrong = null;
  }

  void tapNumber(int n) {
    if (!running) return;
    final result = logic.tap(n);
    final vibrate = AppScope.of(context).pref('vibration');
    setState(() {
      score += logic.points(result);
      switch (result) {
        case RushTap.right:
          if (vibrate) HapticFeedback.selectionClick();
        case RushTap.cleared:
          if (vibrate) HapticFeedback.mediumImpact();
        case RushTap.wrong:
          if (vibrate) HapticFeedback.heavyImpact();
          _wrong = n;
          _flashTicks = 2;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return RoundFrame(
      titleKey: 'numberRush',
      onPause: pauseRound,
      onResume: resumeRound,
      score: score,
      scoreKey: const Key('rush_score'),
      secondsLeft: secondsLeft,
      roundSeconds: roundSeconds,
      running: running,
      earned: earned,
      best: best,
      onPlayAgain: startRound,
      field: !running
          ? const SizedBox.shrink()
          : Column(
              children: [
                const SizedBox(height: 24),
                Text(
                  s.t('rushFind'),
                  style: TextStyle(
                    color: VelloColors.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: Text(
                    '${logic.next}',
                    key: ValueKey('next_${logic.next}'),
                    style: const TextStyle(
                      color: VelloColors.pink,
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
                if (logic.cleared > 0)
                  Text(
                    s.t('rushCleared').replaceAll('{n}', '${logic.cleared}'),
                    key: const Key('rush_cleared'),
                    style: TextStyle(color: VelloColors.muted, fontSize: 12),
                  ),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: GridView.count(
                          crossAxisCount: 4,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [for (final n in logic.grid) _cell(n)],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _cell(int n) {
    final done = n < logic.next;
    final wrong = _wrong == n;
    return GestureDetector(
      key: Key('num_$n'),
      onTapDown: (_) => tapNumber(n),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: wrong
              ? VelloColors.pink
              : done
              ? Colors.transparent
              : VelloColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: done
                ? VelloColors.line.withValues(alpha: 0.4)
                : VelloColors.line,
          ),
        ),
        child: Text(
          '$n',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: done
                ? VelloColors.muted.withValues(alpha: 0.4)
                : VelloColors.text,
          ),
        ),
      ),
    );
  }
}
