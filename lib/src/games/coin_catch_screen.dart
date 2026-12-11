import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../icons.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'challenge_button.dart';
import 'how_to.dart';
import 'feel.dart';

/// One falling thing: a coin (+1) or a bomb (-3).
class FallingItem {
  FallingItem(this.lane, {this.bomb = false});
  final int lane;
  final bool bomb;
  double y = 0; // 0 = top, 1 = basket line
}

/// Coin Catch: coins and bombs fall in three lanes. Tap a lane to move the
/// basket there. 30 seconds. Coin +1, bomb -3 (never below 0).
class CoinCatchScreen extends StatefulWidget {
  const CoinCatchScreen({super.key, this.roundSeconds = 30, this.random});
  final int roundSeconds;
  final Random? random;

  static const lanes = 3;
  static const tick = Duration(milliseconds: 50);

  /// Fall time from top to basket, in ticks (2 seconds).
  static const fallTicks = 40;

  /// A new item every 14 ticks (0.7 seconds).
  static const spawnEvery = 14;

  @override
  State<CoinCatchScreen> createState() => CoinCatchScreenState();
}

class CoinCatchScreenState extends State<CoinCatchScreen> {
  late final Random _rng = widget.random ?? Random();
  Timer? _timer;
  String? _sessionId;
  int score = 0;
  int basket = 1;
  final items = <FallingItem>[];
  int _ticks = 0;
  int? _earned;
  bool _running = false;
  bool _hit = false;

  int get _left => max(
    0,
    widget.roundSeconds - _ticks * CoinCatchScreen.tick.inMilliseconds ~/ 1000,
  );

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

  Future<void> _start() async {
    AppScope.of(context).rememberGame('coin_catch');
    final id = await AppScope.of(context).repo.startGame('coin_catch');
    if (!mounted) return;
    setState(() {
      _sessionId = id;
      score = 0;
      basket = 1;
      items.clear();
      _ticks = 0;
      _earned = null;
      _running = true;
    });
    _timer = Timer.periodic(CoinCatchScreen.tick, (_) => _step());
  }

  void _step() {
    setState(() {
      _ticks++;
      _hit = false;
      if (_ticks % CoinCatchScreen.spawnEvery == 1) {
        items.add(
          FallingItem(
            _rng.nextInt(CoinCatchScreen.lanes),
            bomb: _rng.nextDouble() < 0.2,
          ),
        );
      }
      for (final it in items) {
        it.y += 1 / CoinCatchScreen.fallTicks;
      }
      items.removeWhere((it) {
        if (it.y < 1) return false;
        if (it.lane == basket) {
          if (it.bomb) {
            score = max(0, score - 3);
            _hit = true;
            feel(context, Feel.bad);
          } else {
            score++;
            feel(context, Feel.tap);
          }
        }
        return true;
      });
    });
    if (_left <= 0) _finish();
  }

  void moveTo(int lane) {
    if (_running) setState(() => basket = lane);
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => _running = false);
    final id = _sessionId;
    if (id == null) return;
    final earned = await AppScope.of(context)
        .run((r) => r.finishGame(id, score));
    if (mounted) setState(() => _earned = earned);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('coinCatch')),
        actions: [if (!_running) const HowToButton(titleKey: 'coinCatch')],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  '${s.t('score')}: $score',
                  key: const Key('cc_score'),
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
            value: widget.roundSeconds == 0 ? 0 : _left / widget.roundSeconds,
            minHeight: 2,
            backgroundColor: VelloColors.line,
            valueColor: AlwaysStoppedAnimation(VelloColors.text),
          ),
          Expanded(child: _running ? _field(s) : _result(s)),
        ],
      ),
    );
  }

  Widget _field(S s) {
    return LayoutBuilder(
      builder: (context, box) {
        final laneW = box.maxWidth / CoinCatchScreen.lanes;
        const itemSize = 44.0;
        const basketH = 56.0;
        final travel = box.maxHeight - basketH - itemSize;
        return Directionality(
          // Lanes are physical left/center/right in both languages.
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < CoinCatchScreen.lanes; i++)
                    Expanded(
                      child: GestureDetector(
                        key: Key('cc_lane_$i'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => moveTo(i),
                        child: Container(
                          decoration: BoxDecoration(
                            border: i == 0
                                ? null
                                : Border(
                                    left: BorderSide(color: VelloColors.line),
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Positioned(
                top: 12,
                left: 0,
                right: 0,
                child: Text(
                  s.t('coinCatchRule'),
                  textAlign: TextAlign.center,
                  textDirection: Directionality.of(this.context),
                  style: TextStyle(color: VelloColors.muted, fontSize: 13),
                ),
              ),
              for (final it in items)
                Positioned(
                  left: it.lane * laneW + (laneW - itemSize) / 2,
                  top: it.y * travel,
                  child: IgnorePointer(
                    child: it.bomb
                        ? Container(
                            width: itemSize,
                            height: itemSize,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2C2C2E),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              VIcons.xBold,
                              color: VelloColors.pink,
                              size: 28,
                            ),
                          )
                        : const CoinIcon(size: itemSize),
                  ),
                ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 90),
                left: basket * laneW + 12,
                width: laneW - 24,
                bottom: 12,
                height: basketH - 12,
                child: IgnorePointer(
                  child: Container(
                    key: const Key('cc_basket'),
                    decoration: BoxDecoration(
                      color: _hit ? VelloColors.pink : VelloColors.text,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                        bottom: Radius.circular(18),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
          ChallengeButton(titleKey: 'coinCatch', score: score),
        ],
      ),
    );
  }
}
