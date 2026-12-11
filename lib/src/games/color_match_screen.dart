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

/// Color Match: a color name is shown in a different ink color.
/// Tap the INK color, not the word. 30 seconds; +1 per correct answer,
/// +1 bonus for every 5 in a row. A wrong answer resets the streak.
class ColorMatchScreen extends StatefulWidget {
  const ColorMatchScreen({super.key, this.roundSeconds = 30, this.random});
  final int roundSeconds;
  final Random? random;

  static const colors = [
    (Color(0xFFFF2D6F), 'red'),
    (Color(0xFF22E3F0), 'blue'),
    (Color(0xFFFFC83D), 'yellow'),
    (Color(0xFF34C759), 'green'),
  ];

  @override
  State<ColorMatchScreen> createState() => ColorMatchScreenState();
}

class ColorMatchScreenState extends State<ColorMatchScreen> {
  late final Random _rng = widget.random ?? Random();
  Timer? _timer;
  String? _sessionId;
  int score = 0;
  int _streak = 0;
  int _left = 0;
  int? _earned;
  bool _running = false;
  int _word = 0;
  int ink = 1;
  bool? _lastRight;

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

  void _next() {
    _word = _rng.nextInt(4);
    do {
      ink = _rng.nextInt(4);
    } while (ink == _word);
  }

  Future<void> _start() async {
    AppScope.of(context).rememberGame('color_match');
    final id = await AppScope.of(context).repo.startGame('color_match');
    if (!mounted) return;
    setState(() {
      _sessionId = id;
      score = 0;
      _streak = 0;
      _earned = null;
      _lastRight = null;
      _left = widget.roundSeconds;
      _running = true;
      _next();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _left--);
      if (_left <= 0) _finish();
    });
  }

  void _answer(int choice) {
    if (!_running) return;
    setState(() {
      if (choice == ink) {
        score++;
        _streak++;
        if (_streak % 5 == 0) score++;
        _lastRight = true;
        feel(context, _streak % 5 == 0 ? Feel.good : Feel.tap);
      } else {
        feel(context, Feel.bad);
        _streak = 0;
        _lastRight = false;
      }
      _next();
    });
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
        title: Text(s.t('colorGame')),
        actions: [if (!_running) const HowToButton(titleKey: 'colorGame')],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  '${s.t('score')}: $score',
                  key: const Key('cm_score'),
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
          Expanded(
            child: _running
                ? Column(
                    children: [
                      const SizedBox(height: 24),
                      Text(
                        s.t('colorRule'),
                        style: TextStyle(
                          color: VelloColors.muted,
                          fontSize: 14,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            s.t('color_${ColorMatchScreen.colors[_word].$2}'),
                            key: const Key('cm_word'),
                            style: TextStyle(
                              fontSize: 64,
                              fontWeight: FontWeight.w900,
                              color: ColorMatchScreen.colors[ink].$1,
                            ),
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: _lastRight == null ? 0 : 1,
                        duration: const Duration(milliseconds: 150),
                        child: Icon(
                          _lastRight == true
                              ? VIcons.checkCircleFill
                              : VIcons.xCircleFill,
                          color: _lastRight == true
                              ? VelloColors.green
                              : VelloColors.pink,
                          size: 28,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 2.4,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (var i = 0; i < 4; i++)
                              GestureDetector(
                                key: Key('cm_btn_$i'),
                                onTap: () => _answer(i),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: ColorMatchScreen.colors[i].$1,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  )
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
                        const SizedBox(height: 12),
                        if (_earned != null) ...[
                          Text(
                            s.t('youEarned'),
                            style: TextStyle(color: VelloColors.muted),
                          ),
                          const SizedBox(height: 4),
                          CoinAmount(
                            _earned!,
                            size: 30,
                            weight: FontWeight.w900,
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _start,
                          child: Text(s.t('playAgain')),
                        ),
                        const SizedBox(height: 8),
                        ChallengeButton(titleKey: 'colorGame', score: score),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
