import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'round_frame.dart';
import 'timed_round.dart';

/// Odd One Out rules without any UI: a grid of tiles in one colour, one tile
/// a little lighter. Find it for +1. Every find makes the grid bigger (up to
/// 6x6) and the difference smaller. A wrong tap scores nothing.
class OddOneLogic {
  OddOneLogic(this._rng) {
    next();
  }
  final Random _rng;

  static const maxSide = 6;

  /// Hues that read well on black and white backgrounds.
  static const hues = <double>[340, 190, 45, 265, 150, 15, 210];

  int found = 0;
  late int odd;
  late Color base;
  late Color oddColor;

  int get side => min(2 + found ~/ 3, maxSide);
  int get tiles => side * side;

  /// Lightness gap between the odd tile and the rest, 0.20 down to 0.05.
  double get gap => max(0.05, 0.20 - found * 0.01);

  void next() {
    final hue = hues[_rng.nextInt(hues.length)];
    final l = 0.38 + _rng.nextDouble() * 0.12;
    base = HSLColor.fromAHSL(1, hue, 0.75, l).toColor();
    oddColor = HSLColor.fromAHSL(1, hue, 0.75, min(0.95, l + gap)).toColor();
    odd = _rng.nextInt(tiles);
  }

  /// True when [index] is the odd tile; the board then moves on.
  bool tap(int index) {
    if (index != odd) return false;
    found++;
    next();
    return true;
  }
}

/// Odd One Out: spot the tile with the different shade. 30 seconds.
class OddOneScreen extends StatefulWidget {
  const OddOneScreen({super.key, this.random});
  final Random? random;

  static const roundSeconds = 30;

  @override
  State<OddOneScreen> createState() => OddOneScreenState();
}

class OddOneScreenState extends State<OddOneScreen>
    with TimedRound<OddOneScreen> {
  late final OddOneLogic logic = OddOneLogic(widget.random ?? Random());
  int? _wrong;
  int _flashTicks = 0;

  @override
  String get gameId => 'odd_one';
  @override
  int get roundSeconds => OddOneScreen.roundSeconds;
  @override
  Duration get tick => const Duration(milliseconds: 250);

  @override
  void onRoundStart() {
    logic
      ..found = 0
      ..next();
    _wrong = null;
  }

  @override
  void onTick() {
    if (_flashTicks > 0 && --_flashTicks == 0) _wrong = null;
  }

  void tapTile(int i) {
    if (!running) return;
    final vibrate = AppScope.of(context).pref('vibration');
    setState(() {
      if (logic.tap(i)) {
        score += 1;
        _wrong = null;
        if (vibrate) HapticFeedback.selectionClick();
      } else {
        _wrong = i;
        _flashTicks = 2;
        if (vibrate) HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return RoundFrame(
      titleKey: 'oddOne',
      onPause: pauseRound,
      onResume: resumeRound,
      score: score,
      scoreKey: const Key('odd_score'),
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
                  s.t('oddFind'),
                  style: TextStyle(
                    color: VelloColors.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: GridView.count(
                          key: ValueKey('odd_grid_${logic.side}'),
                          crossAxisCount: logic.side,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (var i = 0; i < logic.tiles; i++) _tile(i),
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

  Widget _tile(int i) {
    final wrong = _wrong == i;
    return GestureDetector(
      key: Key(i == logic.odd ? 'odd_tile' : 'tile_$i'),
      onTapDown: (_) => tapTile(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          color: i == logic.odd ? logic.oddColor : logic.base,
          borderRadius: BorderRadius.circular(logic.side > 4 ? 8 : 12),
          border: Border.all(
            color: wrong ? VelloColors.text : Colors.transparent,
            width: 3,
          ),
        ),
      ),
    );
  }
}
