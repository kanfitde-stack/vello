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

/// Memory Cards: 16 cards, 8 pairs. Score = 5 per pair + bonus for few moves.
/// The server turns the score into coins (and checks the round time).
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key, this.random});
  final Random? random;

  static int scoreFor({required int pairs, required int moves}) =>
      pairs * 5 + (pairs == 8 ? max(0, 40 - moves) : 0);

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  static const _icons = [
    VIcons.starFill,
    VIcons.heartFill,
    VIcons.lightningFill,
    VIcons.diamondFill,
    VIcons.musicNoteFill,
    VIcons.fireFill,
    VIcons.rocketLaunchFill,
    VIcons.pawPrintFill,
  ];
  static const _colors = [
    Color(0xFFFFC83D),
    Color(0xFFFF2D6F),
    Color(0xFF22E3F0),
    Color(0xFF6C3BFF),
    Color(0xFF00B37E),
    Color(0xFFFF5A36),
    Color(0xFF1877F2),
    Color(0xFFB12DFF),
  ];

  late final Random _rng = widget.random ?? Random();
  List<int> _cards = [];
  final Set<int> _matched = {};
  final List<int> _open = [];
  String? _sessionId;
  int _moves = 0;
  int? _earned;
  bool _busy = false;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    AppScope.of(context).rememberGame('memory');
    final id = await AppScope.of(context).repo.startGame('memory');
    if (!mounted) return;
    setState(() {
      _sessionId = id;
      _cards = [
        for (var i = 0; i < 8; i++) ...[i, i],
      ]..shuffle(_rng);
      _matched.clear();
      _open.clear();
      _moves = 0;
      _earned = null;
      _over = false;
    });
  }

  Future<void> _flip(int index) async {
    if (_busy || _over || _matched.contains(index) || _open.contains(index)) {
      return;
    }
    setState(() => _open.add(index));
    if (_open.length < 2) return;

    _moves++;
    final [a, b] = _open;
    if (_cards[a] == _cards[b]) {
      feel(context, Feel.good);
      setState(() {
        _matched.addAll([a, b]);
        _open.clear();
      });
      if (_matched.length == _cards.length) await _finish();
    } else {
      _busy = true;
      feel(context, Feel.bad);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      setState(() {
        _open.clear();
        _busy = false;
      });
    }
  }

  Future<void> _finish() async {
    setState(() => _over = true);
    final id = _sessionId;
    if (id == null) return;
    final score = MemoryScreen.scoreFor(
      pairs: _matched.length ~/ 2,
      moves: _moves,
    );
    final earned = await AppScope.of(context)
        .run((r) => r.finishGame(id, score));
    if (mounted) setState(() => _earned = earned);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('memoryGame')),
        actions: const [HowToButton(titleKey: 'memoryGame')],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  '${s.t('moves')}: $_moves',
                  key: const Key('moves'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${s.t('pairs')}: ${_matched.length ~/ 2}/8',
                  style: TextStyle(fontSize: 16, color: VelloColors.muted),
                ),
              ],
            ),
          ),
          Expanded(
            child: _over
                ? Center(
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
                        ChallengeButton(
                          titleKey: 'memoryGame',
                          score: MemoryScreen.scoreFor(
                            pairs: _matched.length ~/ 2,
                            moves: _moves,
                          ),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                    itemCount: _cards.length,
                    itemBuilder: (context, i) {
                      final shown = _open.contains(i) || _matched.contains(i);
                      final v = _cards[i];
                      return GestureDetector(
                        key: Key('card_$i'),
                        onTap: () => _flip(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color: shown ? _colors[v] : VelloColors.cardHigh,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: VelloColors.line),
                          ),
                          child: shown
                              ? Icon(_icons[v], color: Colors.white, size: 34)
                              : Center(
                                  child: Text(
                                    'v',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: VelloColors.line,
                                    ),
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
