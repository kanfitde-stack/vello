import 'package:material_ui/material_ui.dart';

import 'icons.dart';

/// Vello look: true black, white type, flat surfaces, hairline dividers,
/// one hot accent (pink) and one cool accent (cyan). Gold is only for coins.
class VelloPalette {
  const VelloPalette({
    required this.bg,
    required this.card,
    required this.cardHigh,
    required this.line,
    required this.text,
    required this.muted,
    required this.cyan,
    required this.green,
  });
  final Color bg, card, cardHigh, line, text, muted, cyan, green;

  /// True black, white type.
  static const dark = VelloPalette(
    bg: Color(0xFF000000),
    card: Color(0xFF121212),
    cardHigh: Color(0xFF1F1F1F),
    line: Color(0xFF262626),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFF8E8E93),
    cyan: Color(0xFF22E3F0),
    green: Color(0xFF34C759),
  );

  /// Paper white, black type. Accents darkened a touch for contrast.
  static const light = VelloPalette(
    bg: Color(0xFFFFFFFF),
    card: Color(0xFFF2F2F5),
    cardHigh: Color(0xFFE6E6EB),
    line: Color(0xFFE1E1E6),
    text: Color(0xFF0A0A0A),
    muted: Color(0xFF6E6E73),
    cyan: Color(0xFF0397A8),
    green: Color(0xFF1E9E4A),
  );
}

class VelloColors {
  static VelloPalette _p = VelloPalette.dark;

  /// Switches every colour below. Called by the app when the theme changes.
  static void use(Brightness b) =>
      _p = b == Brightness.light ? VelloPalette.light : VelloPalette.dark;

  static bool get isLight => identical(_p, VelloPalette.light);

  static Color get bg => _p.bg;
  static Color get card => _p.card;
  static Color get cardHigh => _p.cardHigh;
  static Color get line => _p.line;
  static Color get text => _p.text;
  static Color get muted => _p.muted;
  static Color get cyan => _p.cyan;
  static Color get green => _p.green;
  static const pink = Color(0xFFFF2D6F);
  static const gold = Color(0xFFFFC83D);

  /// Story ring (warm sunset sweep).
  static const ring = SweepGradient(
    colors: [
      Color(0xFFFFC83D),
      Color(0xFFFF6A3D),
      Color(0xFFFF2D6F),
      Color(0xFFB12DFF),
      Color(0xFFFFC83D),
    ],
  );
}

ThemeData velloTheme([Brightness brightness = Brightness.dark]) {
  VelloColors.use(brightness);
  final light = brightness == Brightness.light;
  final scheme = (light ? ColorScheme.light : ColorScheme.dark)(
    primary: VelloColors.pink,
    secondary: VelloColors.cyan,
    surface: VelloColors.bg,
    onSurface: VelloColors.text,
    onPrimary: Colors.white,
    outline: VelloColors.line,
  );
  final base = ThemeData(
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: VelloColors.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: light ? Colors.black12 : Colors.white10,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: VelloColors.text,
      displayColor: VelloColors.text,
    ),
    dividerTheme: DividerThemeData(
      color: VelloColors.line,
      thickness: 0.5,
      space: 0,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: VelloColors.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: VelloColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: VelloColors.text,
      ),
      shape: Border(bottom: BorderSide(color: VelloColors.line, width: 0.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VelloColors.pink,
        foregroundColor: Colors.white,
        disabledBackgroundColor: VelloColors.cardHigh,
        disabledForegroundColor: VelloColors.muted,
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: VelloColors.text,
        side: BorderSide(color: VelloColors.line),
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    cardTheme: CardThemeData(
      color: VelloColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: VelloColors.text,
      unselectedLabelColor: VelloColors.muted,
      indicatorColor: VelloColors.text,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: VelloColors.line,
      labelStyle: TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w700,
        fontSize: 15,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VelloColors.cardHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      hintStyle: TextStyle(color: VelloColors.muted),
      labelStyle: TextStyle(color: VelloColors.muted),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colors.white,
      contentTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        color: Colors.black,
        fontWeight: FontWeight.w600,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

String formatCoins(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Coin glyph + number.
class CoinAmount extends StatelessWidget {
  const CoinAmount(
    this.coins, {
    super.key,
    this.size = 15,
    this.color,
    this.weight = FontWeight.w700,
  });
  final int coins;
  final double size;
  final Color? color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CoinIcon(size: size + 2),
        SizedBox(width: size * 0.3),
        Text(
          formatCoins(coins),
          style: TextStyle(
            fontSize: size,
            fontWeight: weight,
            color: color,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// Flat gold coin: a disc with an inner ring and a "V" mark.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: VelloColors.gold,
      ),
      padding: EdgeInsets.all(size * 0.12),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFFE0A410),
            width: size * 0.07,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          'V',
          style: TextStyle(
            fontSize: size * 0.45,
            height: 1,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF9A6A00),
          ),
        ),
      ),
    );
  }
}

/// "+400" coin pill, the main call-to-action on offer rows.
class CoinPill extends StatelessWidget {
  const CoinPill(this.coins, {super.key, this.onTap});
  final int coins;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VelloColors.cardHigh,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CoinIcon(size: 16),
              const SizedBox(width: 4),
              Text(
                '+${formatCoins(coins)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.action,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 10),
  });
  final String title;
  final EdgeInsets padding;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                action!,
                style: TextStyle(
                  color: VelloColors.muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Square app-style icon (like an app on a home screen).
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, required this.color, this.size = 48});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.52),
    );
  }
}

/// Instagram-style story circle with a gradient ring.
class StoryCircle extends StatelessWidget {
  const StoryCircle({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    this.active = true,
    this.onTap,
    this.size = 66,
    this.badge,
  });

  /// Small count on the circle (e.g. achievements ready to claim).
  final int? badge;
  final IconData icon;
  final Color color;
  final String label;
  final bool active;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size + 10,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: size,
                  height: size,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: active ? VelloColors.ring : null,
                    color: active ? null : VelloColors.line,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: VelloColors.bg,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                      ),
                      child: Icon(icon, color: Colors.white, size: size * 0.4),
                    ),
                  ),
                ),
                if (badge != null && badge! > 0)
                  PositionedDirectional(
                    top: -2,
                    end: -2,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: VelloColors.pink,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: VelloColors.bg, width: 2),
                      ),
                      child: Text(
                        '$badge',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: active ? VelloColors.text : VelloColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Vello mark: a "V" of a pink and a white stroke with a gold coin above
/// the right arm. Same geometry as the app icon (assets/brand/logo_1024.png).
class VelloMark extends StatelessWidget {
  const VelloMark({super.key, this.size = 32, this.tile = false});
  final double size;

  /// Draw it on a black rounded tile, like the app icon.
  final bool tile;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _MarkPainter(tile)),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.tile);
  final bool tile;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 1024;
    if (tile) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.width * 0.225),
        ),
        Paint()..color = Colors.black,
      );
    } else {
      // Without the tile the mark fills the box.
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(1.5);
      canvas.translate(-550 * k, -473 * k);
    }
    Paint line(Color c) => Paint()
      ..color = c
      ..strokeWidth = 150 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(300 * k, 340 * k),
      Offset(520 * k, 712 * k),
      line(VelloColors.pink),
    );
    canvas.drawLine(
      Offset(724 * k, 330 * k),
      Offset(512 * k, 730 * k),
      line(tile ? Colors.white : VelloColors.text),
    );
    canvas.drawCircle(
      Offset(812 * k, 200 * k),
      58 * k,
      Paint()..color = VelloColors.gold,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) => true;
}

/// Icon and colour for an avatar id (see avatarIds). Unknown or null ids
/// get the default.
(IconData, Color) avatarStyle(String? id) => switch (id) {
  'cat' => (VIcons.catFill, const Color(0xFFFF2D6F)),
  'ghost' => (VIcons.ghostFill, const Color(0xFF6C3BFF)),
  'alien' => (VIcons.alienFill, const Color(0xFF00B37E)),
  'robot' => (VIcons.robotFill, const Color(0xFF2F6FD6)),
  'crown' => (VIcons.crownFill, const Color(0xFFC98A00)),
  'rocket' => (VIcons.rocketFill, const Color(0xFF0FB5C9)),
  'lightning' => (VIcons.lightningFill, const Color(0xFFFF9500)),
  _ => (VIcons.pawPrintFill, const Color(0xFFFF5A36)),
};

/// Round avatar: white icon on its colour.
class Avatar extends StatelessWidget {
  const Avatar(this.id, {super.key, this.size = 40});
  final String? id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = avatarStyle(id);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// An empty list is an invitation: icon, one line, and the next step.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: VelloColors.muted),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: VelloColors.muted, height: 1.4),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

/// Loading placeholder: grey blocks in the shape of what is coming,
/// breathing slowly instead of a spinner.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.blocks = const [128, 64, 128, 64]});

  /// Heights of the blocks, top to bottom.
  final List<double> blocks;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    key: const Key('skeleton'),
    opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        for (final h in widget.blocks)
          Container(
            height: h,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: VelloColors.card,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
      ],
    ),
  );
}
