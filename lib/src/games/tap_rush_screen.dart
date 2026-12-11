import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'challenge_button.dart';
import 'how_to.dart';
import 'feel.dart';

/// Tap Rush: a circle appears at a random spot; tap it before it moves.
/// 30-second round. Score is sent to the server, which decides the coins.
class TapRushScreen extends StatefulWidget {
  const TapRushScreen({super.key, this.roundSeconds = 30, this.random});
  final int roundSeconds;
  final Random? random;

  @override
  State<TapRushScreen> createState() => _TapRushScreenState();
}

class _TapRushScreenState extends State<TapRushScreen> {
  late final Random _rng = widget.random ?? Random();
  Timer? _timer;
  String? _sessionId;
  int _score = 0;
  int _left = 0;
  int? _earned;
  bool _running = false;
  Alignment _target = Alignment.center;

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
    AppScope.of(context).rememberGame('tap_rush');
    final id = await AppScope.of(context).repo.startGame('tap_rush');
    if (!mounted) return;
    setState(() {
      _sessionId = id;
      _score = 0;
      _earned = null;
      _left = widget.roundSeconds;
      _running = true;
      _moveTarget();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _left--);
      if (_left <= 0) _finish();
    });
  }

  void _moveTarget() {
    _target = Alignment(
      _rng.nextDouble() * 1.6 - 0.8,
      _rng.nextDouble() * 1.6 - 0.8,
    );
  }

  void _hit() {
    if (!_running) return;
    feel(context, Feel.tap);
    setState(() {
      _score += 1;
      _moveTarget();
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => _running = false);
    final id = _sessionId;
    if (id == null) return;
    final earned = await AppScope.of(context)
        .run((r) => r.finishGame(id, _score));
    if (mounted) setState(() => _earned = earned);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('tapRush')),
        actions: [if (!_running) const HowToButton(titleKey: 'tapRush')],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${s.t('score')}: $_score',
                  key: const Key('score'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${s.t('timeLeft')}: $_left',
                  style: const TextStyle(fontSize: 20),
                ),
              ],
            ),
          ),
          Expanded(
            child: _running
                ? Align(
                    alignment: _target,
                    child: GestureDetector(
                      key: const Key('target'),
                      onTap: _hit,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(
                          color: VelloColors.gold,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  )
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.t('roundOver'),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        if (_earned != null) ...[
                          Text(s.t('youEarned')),
                          CoinAmount(_earned!, size: 28),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _start,
                          child: Text(s.t('playAgain')),
                        ),
                        const SizedBox(height: 8),
                        ChallengeButton(titleKey: 'tapRush', score: _score),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
