import 'package:material_ui/material_ui.dart';

class GameInfo {
  const GameInfo({
    required this.id,
    required this.titleKey,
    required this.descKey,
    required this.icon,
    required this.colors,
    this.route,
  });

  final String id;
  final String titleKey;
  final String descKey;
  final IconData icon;
  final List<Color> colors;

  /// Null while the game is not built yet ("coming soon").
  final String? route;
}

const gamesCatalog = <GameInfo>[
  GameInfo(
    id: 'tap_rush',
    titleKey: 'tapRush',
    descKey: 'tapRushDesc',
    icon: Icons.touch_app_rounded,
    colors: [Color(0xFFFFC23D), Color(0xFFFF7A3D)],
    route: '/play/tap-rush',
  ),
  GameInfo(
    id: 'memory',
    titleKey: 'memoryGame',
    descKey: 'memoryDesc',
    icon: Icons.grid_view_rounded,
    colors: [Color(0xFF7C4DFF), Color(0xFFFF4D9D)],
  ),
  GameInfo(
    id: 'color_match',
    titleKey: 'colorGame',
    descKey: 'colorDesc',
    icon: Icons.palette_rounded,
    colors: [Color(0xFF2EE6D6), Color(0xFF1F8FFF)],
  ),
];
