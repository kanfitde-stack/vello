import 'package:material_ui/material_ui.dart';

import '../icons.dart';

class GameInfo {
  const GameInfo({
    required this.id,
    required this.titleKey,
    required this.descKey,
    required this.icon,
    required this.color,
    this.route,
    this.isNew = false,
  });

  final String id;
  final String titleKey;
  final String descKey;
  final IconData icon;
  final Color color;

  /// Null while the game is not built yet ("coming soon").
  final String? route;

  /// Shows a "New" tag on the poster.
  final bool isNew;
}

/// The catalogue with favourites first, each group in catalogue order.
List<GameInfo> favouritesFirst(List<GameInfo> games, Set<String> favs) => [
  ...games.where((g) => favs.contains(g.id)),
  ...games.where((g) => !favs.contains(g.id)),
];

const gamesCatalog = <GameInfo>[
  GameInfo(
    id: 'tap_rush',
    titleKey: 'tapRush',
    descKey: 'tapRushDesc',
    icon: VIcons.handTapFill,
    color: Color(0xFFFF5A36),
    route: '/play/tap-rush',
  ),
  GameInfo(
    id: 'memory',
    titleKey: 'memoryGame',
    descKey: 'memoryDesc',
    icon: VIcons.squaresFourFill,
    color: Color(0xFF6C3BFF),
    route: '/play/memory',
  ),
  GameInfo(
    id: 'color_match',
    titleKey: 'colorGame',
    descKey: 'colorDesc',
    icon: VIcons.paletteFill,
    color: Color(0xFF0FB5C9),
    route: '/play/color-match',
  ),
  GameInfo(
    id: 'coin_catch',
    titleKey: 'coinCatch',
    descKey: 'coinCatchDesc',
    icon: VIcons.coinsFill,
    color: Color(0xFF00B37E),
    route: '/play/coin-catch',
  ),
  GameInfo(
    id: 'stack',
    titleKey: 'stackGame',
    descKey: 'stackDesc',
    icon: VIcons.stackFill,
    color: Color(0xFFFF2D6F),
    route: '/play/stack',
  ),
  GameInfo(
    id: 'quick_math',
    titleKey: 'quickMath',
    descKey: 'quickMathDesc',
    icon: VIcons.mathOperationsFill,
    color: Color(0xFF2F6FD6),
    route: '/play/quick-math',
  ),
  GameInfo(
    id: 'reaction',
    titleKey: 'reaction',
    descKey: 'reactionDesc',
    icon: VIcons.lightningFill,
    color: Color(0xFFFF9500),
    route: '/play/reaction',
  ),
  GameInfo(
    id: 'pattern',
    titleKey: 'patternGame',
    descKey: 'patternDesc',
    icon: VIcons.gridFourFill,
    color: Color(0xFF00B37E),
    route: '/play/pattern',
  ),
  GameInfo(
    id: 'number_rush',
    titleKey: 'numberRush',
    descKey: 'numberRushDesc',
    icon: VIcons.listNumbersFill,
    color: Color(0xFFB0368F),
    route: '/play/number-rush',
  ),
  GameInfo(
    id: 'odd_one',
    titleKey: 'oddOne',
    descKey: 'oddOneDesc',
    icon: VIcons.eyeFill,
    color: Color(0xFF2F6BFF),
    route: '/play/odd-one',
    isNew: true,
  ),
];
