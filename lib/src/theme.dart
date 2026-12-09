import 'package:material_ui/material_ui.dart';

/// Vello brand: deep violet + gold.
class VelloColors {
  static const violet = Color(0xFF3B1E8C);
  static const violetDark = Color(0xFF1E0F4A);
  static const gold = Color(0xFFF5B82E);
  static const surface = Color(0xFFF7F5FC);
}

ThemeData velloTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: VelloColors.violet,
    primary: VelloColors.violet,
    secondary: VelloColors.gold,
    surface: VelloColors.surface,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: VelloColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: VelloColors.violet,
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: VelloColors.gold,
        foregroundColor: VelloColors.violetDark,
        textStyle: const TextStyle(fontWeight: FontWeight.bold),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
      Icon(Icons.stars_rounded, color: VelloColors.gold, size: size + 4),
      const SizedBox(width: 4),
      Text('$coins',
          style: TextStyle(
              fontSize: size, fontWeight: FontWeight.bold, color: color)),
    ]);
  }
}
