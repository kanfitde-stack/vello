import 'package:material_ui/material_ui.dart';

/// Vello brand: night violet background, gold coins, violet/pink accents.
class VelloColors {
  static const bg = Color(0xFF0F0A24);
  static const card = Color(0xFF1C1440);
  static const cardHigh = Color(0xFF281D57);
  static const violet = Color(0xFF7C4DFF);
  static const violetDark = Color(0xFF3B1E8C);
  static const pink = Color(0xFFFF4D9D);
  static const cyan = Color(0xFF2EE6D6);
  static const gold = Color(0xFFFFC23D);
  static const text = Color(0xFFF4F1FF);
  static const muted = Color(0xFFA79FC9);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF7C4DFF), Color(0xFF4A22C9), Color(0xFF2A1374)],
  );
}

ThemeData velloTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: VelloColors.violet,
    brightness: Brightness.dark,
    primary: VelloColors.violet,
    secondary: VelloColors.gold,
    surface: VelloColors.bg,
    onSurface: VelloColors.text,
  );
  final base = ThemeData(
    colorScheme: scheme,
    brightness: Brightness.dark,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: VelloColors.bg,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
        bodyColor: VelloColors.text, displayColor: VelloColors.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: VelloColors.bg,
      foregroundColor: VelloColors.text,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
          fontFamily: 'Cairo', fontSize: 20, fontWeight: FontWeight.w800,
          color: VelloColors.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: VelloColors.card,
      indicatorColor: VelloColors.violet.withValues(alpha: 0.25),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(
          fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VelloColors.gold,
        foregroundColor: VelloColors.bg,
        disabledBackgroundColor: VelloColors.cardHigh,
        textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    cardTheme: CardThemeData(
      color: VelloColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: VelloColors.text,
      unselectedLabelColor: VelloColors.muted,
      indicatorColor: VelloColors.gold,
      dividerColor: Colors.transparent,
      labelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VelloColors.card,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      labelStyle: const TextStyle(color: VelloColors.muted),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: VelloColors.cardHigh,
      contentTextStyle: TextStyle(fontFamily: 'Cairo', color: VelloColors.text),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Gold coin + number, used across screens.
class CoinAmount extends StatelessWidget {
  const CoinAmount(this.coins, {super.key, this.size = 18, this.color});
  final int coins;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      CoinIcon(size: size + 4),
      const SizedBox(width: 4),
      Text(_fmt(coins),
          style: TextStyle(
              fontSize: size, fontWeight: FontWeight.w800, color: color)),
    ]);
  }

  static String _fmt(int n) {
    final s = n.abs().toString();
    final b = StringBuffer(n < 0 ? '-' : '');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [Color(0xFFFFE08A), VelloColors.gold]),
      ),
      child: Icon(Icons.star_rounded, size: size * 0.7, color: const Color(0xFFB07A00)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const Spacer(),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(action!,
                style: const TextStyle(color: VelloColors.gold, fontWeight: FontWeight.w700)),
          ),
      ]),
    );
  }
}

/// Round icon tile with a gradient, used for games and rewards.
class GradientIcon extends StatelessWidget {
  const GradientIcon(this.icon, {super.key, required this.colors, this.size = 52});
  final IconData icon;
  final List<Color> colors;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.55),
    );
  }
}
