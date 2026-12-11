import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'round_frame.dart';
import 'timed_round.dart';

enum PatternTap { right, done, wrong }

/// Pattern rules without any UI: a sequence of tiles on a 3x3 grid that the
/// player repeats. A full repeat scores twice its length and adds a tile;
/// a mistake starts over at 3 tiles.
class PatternLogic {
  PatternLogic(this._rng);
  final Random _rng;

  static const tiles = 9;
  static const startLength = 3;

  List<int> seq = const [];
  int pos = 0;

  void newSequence(int length) {
    seq = [for (var i = 0; i < length; i++) _rng.nextInt(tiles)];
    pos = 0;
  }

  /// Points for repeating the whole sequence.
  int get pointsForSequence => seq.length * 2;

  PatternTap tap(int tile) {
    if (tile != seq[pos]) return PatternTap.wrong;
    pos++;
    return pos == seq.length ? PatternTap.done : PatternTap.right;
  }
}

/// Pattern: watch the tiles light up, then tap them in the same order.
/// 45 seconds. The sequence grows by one after every full repeat.
class PatternScreen extends StatefulWidget {
  const PatternScreen({super.key, this.random});
  final Random? random;

  static const roundSeconds = 45;

  /// Ticks a tile stays lit, plus one dark tick between tiles.
  static const litTicks = 3;

  @override
  State<PatternScreen> createState() => PatternScreenState();
}

class PatternScreenState extends State<PatternScreen>
    with TimedRound<PatternScreen> {
  late final PatternLogic logic = PatternLogic(widget.random ?? Random());

  /// True while the sequence is playing; taps are ignored.
  bool showing = true;
  int _showTicks = 0;
  int? _flash;
  int? _wrong;

  @override
  String get gameId => 'pattern';
  @override
  int get roundSeconds => PatternScreen.roundSeconds;
  @override
  Duration get tick => const Duration(milliseconds: 150);

  @override
  void onRoundStart() => _play(PatternLogic.startLength);

  void _play(int length) {
    logic.newSequence(length);
    showing = true;
    _showTicks = -3; // short pause before the first tile
    _flash = null;
  }

  @override
  void onTick() {
    if (!showing) {
      _flash = null;
      return;
    }
    _showTicks++;
    const step = PatternScreen.litTicks + 1;
    if (_showTicks < 0) return;
    final i = _showTicks ~/ step;
    if (i >= logic.seq.length) {
      showing = false;
      _flash = null;
      _wrong = null;
      return;
    }
    _flash = _showTicks % step < PatternScreen.litTicks ? logic.seq[i] : null;
  }

  void tapTile(int tile) {
    if (!running || showing) return;
    final result = logic.tap(tile);
    final vibrate = AppScope.of(context).pref('vibration');
    setState(() {
      _flash = tile;
      switch (result) {
        case PatternTap.right:
          if (vibrate) HapticFeedback.selectionClick();
        case PatternTap.done:
          if (vibrate) HapticFeedback.mediumImpact();
          score += logic.pointsForSequence;
          _play(logic.seq.length + 1);
        case PatternTap.wrong:
          if (vibrate) HapticFeedback.heavyImpact();
          _wrong = tile;
          _play(PatternLogic.startLength);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return RoundFrame(
      titleKey: 'patternGame',
      onPause: pauseRound,
      onResume: resumeRound,
      score: score,
      scoreKey: const Key('pattern_score'),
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
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: Text(
                    showing ? s.t('patternWatch') : s.t('patternGo'),
                    key: ValueKey(showing),
                    style: TextStyle(
                      color: showing ? VelloColors.muted : VelloColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  s.t('patternLen').replaceAll('{n}', '${logic.seq.length}'),
                  key: const Key('pattern_len'),
                  style: const TextStyle(
                    color: VelloColors.pink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: GridView.count(
                          crossAxisCount: 3,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (var i = 0; i < PatternLogic.tiles; i++)
                              GestureDetector(
                                key: Key('tile_$i'),
                                onTapDown: (_) => tapTile(i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 90),
                                  decoration: BoxDecoration(
                                    color: _wrong == i
                                        ? VelloColors.pink
                                        : _flash == i
                                        ? VelloColors.cyan
                                        : VelloColors.card,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: VelloColors.line),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
