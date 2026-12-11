/// Rules for the Stack game, kept apart from the widget so they can be
/// tested. Positions and widths are fractions of the play area width (0..1).
class StackDrop {
  const StackDrop({
    required this.left,
    required this.width,
    required this.points,
    required this.perfect,
  });

  /// The placed block after trimming the overhang.
  final double left;
  final double width;
  final int points;
  final bool perfect;
  bool get missed => width <= 0;
}

class StackLogic {
  StackLogic._();

  /// Drops closer than this to the block below count as perfect: the block
  /// snaps into place and keeps its full width.
  static const perfectTolerance = 0.02;

  /// Places a block of [width] at [left] on top of a block at [prevLeft]
  /// with the same width. Perfect = 2 points, any overlap = 1, miss = 0.
  static StackDrop drop({
    required double prevLeft,
    required double width,
    required double left,
  }) {
    if ((left - prevLeft).abs() <= perfectTolerance) {
      return StackDrop(left: prevLeft, width: width, points: 2, perfect: true);
    }
    final start = left > prevLeft ? left : prevLeft;
    final end = (left + width) < (prevLeft + width)
        ? left + width
        : prevLeft + width;
    final overlap = end - start;
    if (overlap <= 0) {
      return const StackDrop(left: 0, width: 0, points: 0, perfect: false);
    }
    return StackDrop(left: start, width: overlap, points: 1, perfect: false);
  }
}
