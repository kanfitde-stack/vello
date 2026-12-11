import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';

/// Shared round logic for timed games: opens a server session, ticks a
/// clock, sends the score at the end and remembers the previous best.
mixin TimedRound<T extends StatefulWidget> on State<T> {
  String get gameId;
  int get roundSeconds;
  Duration get tick;

  /// Called when a round starts (reset the board).
  void onRoundStart();

  /// Called on every tick while running, inside setState.
  void onTick();

  Timer? _timer;
  AppLifecycleListener? _life;

  /// True while the app is in the background mid-round; the clock waits.
  bool paused = false;
  String? _sessionId;
  int score = 0;
  int ticks = 0;
  int? earned;
  bool running = false;
  int? best;

  int get secondsLeft =>
      max(0, roundSeconds - ticks * tick.inMilliseconds ~/ 1000);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => startRound());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life?.dispose();
    super.dispose();
  }

  /// Stops the clock (app went to the background). A phone call no longer
  /// eats the round.
  void pauseRound() {
    if (!running || paused) return;
    _timer?.cancel();
    setState(() => paused = true);
  }

  void resumeRound() {
    if (!paused) return;
    setState(() => paused = false);
    if (running) _startClock();
  }

  void _startClock() {
    _timer?.cancel();
    _timer = Timer.periodic(tick, (_) {
      setState(() {
        ticks++;
        onTick();
      });
      if (secondsLeft <= 0) _finish();
    });
  }

  Future<void> startRound() async {
    final repo = AppScope.of(context).repo;
    AppScope.of(context).rememberGame(gameId);
    final id = await repo.startGame(gameId);
    final bests = await repo.bestScores().catchError((_) => <String, int>{});
    if (!mounted) return;
    setState(() {
      _sessionId = id;
      best = bests[gameId];
      score = 0;
      ticks = 0;
      earned = null;
      running = true;
      onRoundStart();
    });
    _life ??= AppLifecycleListener(onHide: pauseRound, onShow: resumeRound);
    paused = false;
    _startClock();
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => running = false);
    final id = _sessionId;
    if (id == null) return;
    final got = await AppScope.of(context).run((r) => r.finishGame(id, score));
    if (mounted) setState(() => earned = got);
  }
}
