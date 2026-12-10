import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../icons.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Pink strip with a live countdown while the owner's double-coins boost
/// is on. Shows nothing otherwise.
class BoostBanner extends StatelessWidget {
  const BoostBanner({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 10),
  });
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final until = boostUntil(AppScope.of(context).config);
    if (until == null || !until.isAfter(DateTime.now())) {
      return const SizedBox.shrink();
    }
    return _Live(until: until, margin: margin);
  }
}

class _Live extends StatefulWidget {
  const _Live({required this.until, required this.margin});
  final DateTime until;
  final EdgeInsets margin;

  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final left = widget.until.difference(DateTime.now());
    if (left.isNegative) return const SizedBox.shrink();
    String two(int n) => n.toString().padLeft(2, '0');
    final t =
        '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    return Container(
      key: const Key('boost_banner'),
      margin: widget.margin,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: VelloColors.pink,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Text(
            '×2',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('boostTitle'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  s.t('boostEnds').replaceAll('{t}', t),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const Icon(VIcons.lightningFill, color: Colors.white, size: 24),
        ],
      ),
    );
  }
}
