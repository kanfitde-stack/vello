import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'challenge_button.dart';
import 'how_to.dart';
import 'stack_logic.dart';

/// Stack: a block slides from side to side; tap to drop it on the tower.
/// The part that hangs over is cut off. Perfect drop +2, any overlap +1.
/// Missing the tower entirely starts a new tower (the score stays).
/// 45 seconds.
class StackScreen extends StatefulWidget {
  const StackScreen({super.key});

  static const roundSeconds = 45;
  static const tick = Duration(milliseconds: 40);
  static const startWidth = 0.6;

  @override
  State<StackScreen> createState() => StackScreenState();
}

class _Block {
  const _Block(this.left, this.width);
  final double left;
  final double width;
}

class StackScreenState extends State<StackScreen> {
  Timer? _timer;
  String? _sessionId;
  int score = 0;
  int _ticks = 0;
  int? _earned;
  bool running = false;

  final _tower = <_Block>[];
  double moverLeft = 0;
  double _dir = 1;

  /// Shown for a moment after a drop: 'perfect' or 'missed'.
  String? _flash;
  int _flashUntil = 0;

  double get topLeft => _tower.last.left;
  double get _width => _tower.last.width;

  int get _left => max(
    0,
    StackScreen.roundSeconds - _ticks * StackScreen.tick.inMilliseconds ~/ 1000,
  );

  /// Speed grows with the tower, so tall towers get harder.
  double get _speed => 0.012 + 0.0008 * min(_tower.length, 15);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _newTower() {
    _tower
      ..clear()
      ..add(
        const _Block((1 - StackScreen.startWidth) / 2, StackScreen.startWidth),
      );
    _spawn();
  }

  void _spawn() {
    // Alternate the side the next block comes from.
    final fromLeft = _tower.length.isOdd;
    moverLeft = fromLeft ? 0 : 1 - _width;
    _dir = fromLeft ? 1 : -1;
  }

  Future<void> _start() async {
    AppScope.of(context).rememberGame('stack');
    final id = await AppScope.of(context).repo.startGame('stack');
    if (!mounted) return;
    setState(() {
      _sessionId = id;
      score = 0;
      _ticks = 0;
      _earned = null;
      _flash = null;
      running = true;
      _newTower();
    });
    _timer = Timer.periodic(StackScreen.tick, (_) => _step());
  }

  void _step() {
    setState(() {
      _ticks++;
      moverLeft += _dir * _speed;
      final maxLeft = 1 - _width;
      if (moverLeft >= maxLeft) {
        moverLeft = maxLeft;
        _dir = -1;
      } else if (moverLeft <= 0) {
        moverLeft = 0;
        _dir = 1;
      }
      if (_ticks >= _flashUntil) _flash = null;
    });
    if (_left <= 0) _finish();
  }

  void drop() {
    if (!running) return;
    final d = StackLogic.drop(
      prevLeft: topLeft,
      width: _width,
      left: moverLeft,
    );
    final app = AppScope.of(context);
    setState(() {
      score += d.points;
      _flashUntil = _ticks + 12;
      if (d.missed) {
        _flash = 'missed';
        if (app.pref('vibration')) HapticFeedback.heavyImpact();
        _newTower();
        return;
      }
      _flash = d.perfect ? 'perfect' : null;
      if (app.pref('vibration')) {
        d.perfect
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.selectionClick();
      }
      _tower.add(_Block(d.left, d.width));
      _spawn();
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => running = false);
    final id = _sessionId;
    if (id == null) return;
    final earned = await AppScope.of(context)
        .run((r) => r.finishGame(id, score));
    if (mounted) setState(() => _earned = earned);
  }

  // Pink, the text colour (white on dark, black on light) and cyan.
  Color _blockColor(int i) =>
      [VelloColors.pink, VelloColors.text, VelloColors.cyan][i % 3];

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('stackGame')),
        actions: [if (!running) const HowToButton(titleKey: 'stackGame')],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  '${s.t('score')}: $score',
                  key: const Key('st_score'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${s.t('timeLeft')}: $_left',
                  style: const TextStyle(fontSize: 18),
                ),
              ],
            ),
          ),
          LinearProgressIndicator(
            value: _left / StackScreen.roundSeconds,
            minHeight: 2,
            backgroundColor: VelloColors.line,
            valueColor: AlwaysStoppedAnimation(VelloColors.text),
          ),
          Expanded(child: running ? _field(s) : _result(s)),
        ],
      ),
    );
  }

  Widget _field(S s) {
    return GestureDetector(
      key: const Key('st_field'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => drop(),
      child: LayoutBuilder(
        builder: (context, box) {
          const blockH = 30.0;
          const gap = 2.0;
          final w = box.maxWidth - 32;
          // Keep the top of the tower around the middle of the screen.
          final visible = max(
            1,
            ((box.maxHeight * 0.55) / (blockH + gap)).floor(),
          );
          final first = max(0, _tower.length - visible);
          final shown = _tower.sublist(first);
          double yFor(int row) =>
              box.maxHeight - 24 - (row + 1) * (blockH + gap);

          return Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                // The tower height, huge and quiet behind the blocks.
                Positioned.fill(
                  top: 24,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Text(
                      '${_tower.length - 1}',
                      style: TextStyle(
                        fontSize: 140,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        color: VelloColors.line,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  child: Text(
                    s.t('stackRule'),
                    textAlign: TextAlign.center,
                    textDirection: Directionality.of(this.context),
                    style: TextStyle(color: VelloColors.muted, fontSize: 13),
                  ),
                ),
                for (var i = 0; i < shown.length; i++)
                  Positioned(
                    left: 16 + shown[i].left * w,
                    width: shown[i].width * w,
                    top: yFor(i),
                    height: blockH,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _blockColor(
                          first + i,
                        ).withValues(alpha: i == shown.length - 1 ? 1 : 0.55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                // The moving block.
                Positioned(
                  key: const Key('st_mover'),
                  left: 16 + moverLeft * w,
                  width: _width * w,
                  top: yFor(shown.length),
                  height: blockH,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _blockColor(_tower.length),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                if (_flash != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: yFor(shown.length) - 44,
                    child: Text(
                      s.t(_flash == 'perfect' ? 'stackPerfect' : 'stackMissed'),
                      textAlign: TextAlign.center,
                      textDirection: Directionality.of(this.context),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: _flash == 'perfect'
                            ? VelloColors.pink
                            : VelloColors.muted,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _result(S s) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            s.t('roundOver'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          if (_earned != null) ...[
            Text(s.t('youEarned'), style: TextStyle(color: VelloColors.muted)),
            const SizedBox(height: 4),
            CoinAmount(_earned!, size: 30, weight: FontWeight.w900),
          ],
          const SizedBox(height: 24),
          FilledButton(onPressed: _start, child: Text(s.t('playAgain'))),
          const SizedBox(height: 8),
          ChallengeButton(titleKey: 'stackGame', score: score),
        ],
      ),
    );
  }
}
