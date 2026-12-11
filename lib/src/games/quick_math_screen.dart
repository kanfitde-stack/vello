import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'round_frame.dart';
import 'timed_round.dart';

/// One sum shown on screen, right or wrong.
class MathProblem {
  const MathProblem(this.a, this.op, this.b, this.shown);
  final int a;
  final String op;
  final int b;
  final int shown;

  int get answer => switch (op) {
    '+' => a + b,
    '-' => a - b,
    _ => a * b,
  };
  bool get isTrue => shown == answer;

  /// Harder sums as the player gets more right: + and - up to 10, then up to
  /// 20, then small times tables. Half are wrong, off by 1 to 3.
  static MathProblem make(Random rng, int level) {
    final op = level < 5
        ? '+'
        : level < 12
        ? (rng.nextBool() ? '+' : '-')
        : ['+', '-', '×'][rng.nextInt(3)];
    final top = op == '×' ? 9 : (level < 12 ? 10 : 20);
    var a = rng.nextInt(top) + 1;
    var b = rng.nextInt(top) + 1;
    if (op == '-' && b > a) (a, b) = (b, a);
    final p = MathProblem(a, op, b, 0);
    final wrong = rng.nextBool();
    final off = (rng.nextInt(3) + 1) * (rng.nextBool() ? 1 : -1);
    if (!wrong) return MathProblem(a, op, b, p.answer);
    // Never below zero, never equal to the real answer.
    final shown = p.answer + off < 0 ? p.answer + off.abs() : p.answer + off;
    return MathProblem(a, op, b, shown);
  }
}

/// Quick Math: is the sum right? 30 seconds. +1 per right answer and +1
/// bonus for every 5 in a row; a wrong answer only breaks the streak.
class QuickMathScreen extends StatefulWidget {
  const QuickMathScreen({super.key, this.random});
  final Random? random;

  static const roundSeconds = 30;

  @override
  State<QuickMathScreen> createState() => QuickMathScreenState();
}

class QuickMathScreenState extends State<QuickMathScreen>
    with TimedRound<QuickMathScreen> {
  late final Random _rng = widget.random ?? Random();
  late MathProblem problem;
  int _streak = 0;
  int _right = 0;
  bool? _last;

  @override
  String get gameId => 'quick_math';
  @override
  int get roundSeconds => QuickMathScreen.roundSeconds;
  @override
  Duration get tick => const Duration(seconds: 1);

  @override
  void onRoundStart() {
    _streak = 0;
    _right = 0;
    _last = null;
    problem = MathProblem.make(_rng, 0);
  }

  @override
  void onTick() {}

  void answer(bool saysTrue) {
    if (!running) return;
    final ok = saysTrue == problem.isTrue;
    if (AppScope.of(context).pref('vibration')) {
      ok ? HapticFeedback.selectionClick() : HapticFeedback.heavyImpact();
    }
    setState(() {
      if (ok) {
        _right++;
        _streak++;
        score += 1 + (_streak % 5 == 0 ? 1 : 0);
      } else {
        _streak = 0;
      }
      _last = ok;
      problem = MathProblem.make(_rng, _right);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return RoundFrame(
      titleKey: 'quickMath',
      onPause: pauseRound,
      onResume: resumeRound,
      score: score,
      scoreKey: const Key('qm_score'),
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
                  s.t('quickMathRule'),
                  style: TextStyle(color: VelloColors.muted, fontSize: 14),
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          '${problem.a} ${problem.op} ${problem.b} = ${problem.shown}',
                          key: const Key('qm_problem'),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 64,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                AnimatedOpacity(
                  opacity: _last == null ? 0 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: Text(
                    _streak >= 2 ? '×$_streak' : ' ',
                    style: const TextStyle(
                      color: VelloColors.pink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      for (final (val, icon, color, key) in [
                        (true, VIcons.checkBold, VelloColors.green, 'qm_true'),
                        (false, VIcons.xBold, VelloColors.pink, 'qm_false'),
                      ]) ...[
                        if (!val) const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 96,
                            child: FilledButton(
                              key: Key(key),
                              style: FilledButton.styleFrom(
                                backgroundColor: color,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              onPressed: () => answer(val),
                              child: Icon(icon, size: 40),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
    );
  }
}
