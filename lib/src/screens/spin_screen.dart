import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/economy.dart';
import '../data/models.dart';
import '../data/rewards_repository.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Daily lucky spin. The server draws the prize first; the wheel then spins
/// and slows down onto the slot it was told, ticking past each slice.
class SpinScreen extends StatefulWidget {
  const SpinScreen({super.key});

  static const spinTime = Duration(milliseconds: 4200);

  @override
  State<SpinScreen> createState() => SpinScreenState();
}

class SpinScreenState extends State<SpinScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: SpinScreen.spinTime,
  );
  late Animation<double> _angle = const AlwaysStoppedAnimation(0);

  bool? _available;
  bool _extraUsed = false;
  bool _busy = false;
  bool _done = false;
  SpinResult? result;
  int _lastSlice = 0;

  static final _seg = 2 * pi / Economy.spinCoins.length;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ok = await AppScope.of(context).repo.spinAvailable();
      if (mounted) setState(() => _available = ok);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _tick() {
    final slice = (_angle.value / _seg).floor();
    if (slice != _lastSlice) {
      _lastSlice = slice;
      if (AppScope.of(context).pref('vibration')) {
        HapticFeedback.selectionClick();
      }
    }
  }

  /// Watch a rewarded ad, then spin once more (once a day).
  Future<void> _extra() async {
    final s = S.of(context);
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final watched = await app.ads.showRewarded(userId: app.repo.userId);
      if (!watched) return;
      await app.run((r) => r.afterAdWatched());
      // The server credits the ad first; wait for it before spinning.
      var ok = false;
      for (var i = 0; i < 5 && !ok; i++) {
        ok = await app.repo.extraSpinAvailable();
        if (!ok) await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (!ok) throw RewardsException('no_extra_spin');
      setState(() {
        _extraUsed = true;
        _done = false;
        result = null;
      });
      _ctrl.reset();
      await _spin(extra: true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _spin({bool extra = false}) async {
    final s = S.of(context);
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final r = extra
          ? await app.repo.spinWheelExtra()
          : await app.repo.spinWheel();
      // Land the middle of the drawn slot under the pointer (top), after
      // six full turns.
      final target = 6 * 2 * pi - (r.slot + 0.5) * _seg;
      setState(() {
        result = r;
        _angle = Tween<double>(
          begin: 0,
          end: target,
        ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutQuart));
      });
      await _ctrl.forward(from: 0);
      if (app.pref('vibration')) HapticFeedback.heavyImpact();
      await app.refresh();
      if (mounted) setState(() => _done = true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(s.error(e))));
      if (mounted) setState(() => _available = false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showOdds(BuildContext context) {
    final s = S.of(context);
    final chances = Economy.spinChances();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VelloColors.card,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            key: const Key('odds_sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('prizeChances'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.t('prizeChancesSub'),
                style: TextStyle(color: VelloColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < Economy.spinCoins.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      CoinAmount(
                        Economy.spinCoins[i],
                        size: 16,
                        weight: FontWeight.w800,
                      ),
                      const Spacer(),
                      Text(
                        '${chances[i] % 1 == 0 ? chances[i].toInt() : chances[i].toStringAsFixed(1)}%',
                        key: Key('odds_$i'),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final canSpin = _available == true && result == null && !_busy;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('luckySpin')),
        actions: [
          IconButton(
            key: const Key('spin_odds'),
            tooltip: s.t('prizeChances'),
            icon: const Icon(VIcons.question),
            onPressed: () => _showOdds(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 8),
              Text(
                s.t('spinSub'),
                textAlign: TextAlign.center,
                style: TextStyle(color: VelloColors.muted, fontSize: 14),
              ),
              const Spacer(),
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _ctrl,
                      builder: (_, _) => Transform.rotate(
                        angle: _angle.value,
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _WheelPainter(
                            slice: VelloColors.card,
                            line: VelloColors.bg,
                            text: VelloColors.text,
                          ),
                        ),
                      ),
                    ),
                    // Hub.
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: VelloColors.bg,
                        shape: BoxShape.circle,
                        border: Border.all(color: VelloColors.text, width: 3),
                      ),
                      child: const Center(child: CoinIcon(size: 30)),
                    ),
                    // Pointer.
                    Positioned(
                      top: -2,
                      child: CustomPaint(
                        size: const Size(28, 30),
                        painter: _PointerPainter(VelloColors.text),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 72,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (c, a) => ScaleTransition(
                    scale: Tween(begin: 0.6, end: 1.0).animate(
                      CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                    ),
                    child: FadeTransition(opacity: a, child: c),
                  ),
                  child: _done && result != null
                      ? Column(
                          key: const ValueKey('won'),
                          children: [
                            Text(
                              s.t('youEarned'),
                              style: TextStyle(color: VelloColors.muted),
                            ),
                            CoinAmount(
                              result!.coins,
                              size: 32,
                              weight: FontWeight.w900,
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const Key('spin_go'),
                  onPressed: canSpin ? () => _spin() : null,
                  child: Text(
                    _available == false || _done
                        ? s.t('spinTomorrow')
                        : s.t('spinGo'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: _done && !_extraUsed
                    ? TextButton.icon(
                        key: const Key('spin_extra'),
                        onPressed: _busy ? null : _extra,
                        icon: const Icon(VIcons.playCircleFill),
                        label: Text(s.t('spinExtra')),
                      )
                    : null,
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eight flat slices: dark and pink in turn, the 500 jackpot in gold (gold
/// is kept for coins). Amounts read outward from the centre.
class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.slice, required this.line, required this.text});
  final Color slice;
  final Color line;
  final Color text;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final n = Economy.spinCoins.length;
    final seg = 2 * pi / n;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < n; i++) {
      final jackpot = i == n - 1;
      final color = jackpot
          ? VelloColors.gold
          : (i.isEven ? slice : VelloColors.pink);
      // Slot 0 starts at the top (-pi/2) and slots go clockwise.
      canvas.drawArc(
        rect,
        -pi / 2 + i * seg,
        seg,
        true,
        Paint()..color = color,
      );
      canvas.drawArc(
        rect,
        -pi / 2 + i * seg,
        seg,
        true,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );

      final mid = -pi / 2 + (i + 0.5) * seg;
      final tp = TextPainter(
        text: TextSpan(
          text: '${Economy.spinCoins[i]}',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: r * 0.15,
            fontWeight: FontWeight.w900,
            color: jackpot
                ? const Color(0xFF1A1200)
                : (i.isEven ? text : Colors.white),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(mid);
      // Amounts read outward from the hub, like on a real prize wheel.
      canvas.translate(r * 0.62, 0);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(
      c,
      r - 1.5,
      Paint()
        ..color = VelloColors.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.slice != slice || old.line != line || old.text != text;
}

class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}
