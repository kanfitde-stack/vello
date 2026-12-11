import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'round_frame.dart';
import 'timed_round.dart';

enum ReactionPhase { wait, go, early, hit, slow }

/// Reaction: wait for the screen to turn pink, then tap as fast as you can.
/// Faster taps score more (5 under 250 ms, down to 1 under a second). A tap
/// before pink scores nothing. 30 seconds of tries.
class ReactionScreen extends StatefulWidget {
  const ReactionScreen({super.key, this.random});
  final Random? random;

  static const roundSeconds = 30;
  static const tick = Duration(milliseconds: 20);

  /// Points for a reaction time in milliseconds.
  static int pointsFor(int ms) => ms < 250
      ? 5
      : ms < 350
      ? 4
      : ms < 450
      ? 3
      : ms < 600
      ? 2
      : ms < 1000
      ? 1
      : 0;

  @override
  State<ReactionScreen> createState() => ReactionScreenState();
}

class ReactionScreenState extends State<ReactionScreen>
    with TimedRound<ReactionScreen> {
  late final Random _rng = widget.random ?? Random();
  ReactionPhase phase = ReactionPhase.wait;
  int _phaseTicks = 0;
  int _waitTicks = 0;
  int? lastMs;

  static const _pauseTicks = 35; // 0.7 s between tries
  static const _timeoutTicks = 50; // 1 s to react

  @override
  String get gameId => 'reaction';
  @override
  int get roundSeconds => ReactionScreen.roundSeconds;
  @override
  Duration get tick => ReactionScreen.tick;

  void _nextTry() {
    phase = ReactionPhase.wait;
    _phaseTicks = 0;
    // 1.2 to 3 seconds before pink.
    _waitTicks = 60 + _rng.nextInt(90);
  }

  @override
  void onRoundStart() {
    lastMs = null;
    _nextTry();
  }

  @override
  void onTick() {
    _phaseTicks++;
    switch (phase) {
      case ReactionPhase.wait:
        if (_phaseTicks >= _waitTicks) {
          phase = ReactionPhase.go;
          _phaseTicks = 0;
        }
      case ReactionPhase.go:
        if (_phaseTicks >= _timeoutTicks) {
          phase = ReactionPhase.slow;
          _phaseTicks = 0;
        }
      case ReactionPhase.early || ReactionPhase.hit || ReactionPhase.slow:
        if (_phaseTicks >= _pauseTicks) _nextTry();
    }
  }

  void tap() {
    if (!running) return;
    final vibrate = AppScope.of(context).pref('vibration');
    setState(() {
      switch (phase) {
        case ReactionPhase.wait:
          phase = ReactionPhase.early;
          _phaseTicks = 0;
          if (vibrate) HapticFeedback.heavyImpact();
        case ReactionPhase.go:
          lastMs = _phaseTicks * ReactionScreen.tick.inMilliseconds;
          score += ReactionScreen.pointsFor(lastMs!);
          phase = ReactionPhase.hit;
          _phaseTicks = 0;
          if (vibrate) HapticFeedback.mediumImpact();
        default:
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final (bg, fg, text) = switch (phase) {
      ReactionPhase.wait => (
        VelloColors.card,
        VelloColors.muted,
        s.t('reactWait'),
      ),
      ReactionPhase.go => (VelloColors.pink, Colors.white, s.t('reactGo')),
      ReactionPhase.early => (
        VelloColors.card,
        VelloColors.text,
        s.t('reactEarly'),
      ),
      ReactionPhase.hit => (
        VelloColors.card,
        VelloColors.text,
        '$lastMs ms  +${ReactionScreen.pointsFor(lastMs ?? 9999)}',
      ),
      ReactionPhase.slow => (
        VelloColors.card,
        VelloColors.muted,
        s.t('reactSlow'),
      ),
    };
    return RoundFrame(
      titleKey: 'reaction',
      onPause: pauseRound,
      onResume: resumeRound,
      score: score,
      scoreKey: const Key('rx_score'),
      secondsLeft: secondsLeft,
      roundSeconds: roundSeconds,
      running: running,
      earned: earned,
      best: best,
      onPlayAgain: startRound,
      field: GestureDetector(
        key: const Key('rx_field'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => tap(),
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(24),
          ),
          alignment: Alignment.center,
          child: Text(
            text,
            textAlign: TextAlign.center,
            textDirection: phase == ReactionPhase.hit
                ? TextDirection.ltr
                : null,
            style: TextStyle(
              fontSize: phase == ReactionPhase.go ? 56 : 28,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
