import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';

/// How a moment in a game should feel.
enum Feel {
  /// A right tap: a light tick.
  tap,

  /// Something good finished (a cleared board, a perfect drop).
  good,

  /// A miss or a wrong tap.
  bad,
}

/// Game feedback in one place: a vibration when "Vibration" is on and the
/// system click when "Game sounds" is on. Misses only vibrate, so a wrong tap
/// never sounds like a right one.
void feel(BuildContext context, Feel f) {
  final app = AppScope.of(context);
  if (app.pref('vibration')) {
    switch (f) {
      case Feel.tap:
        HapticFeedback.selectionClick();
      case Feel.good:
        HapticFeedback.mediumImpact();
      case Feel.bad:
        HapticFeedback.heavyImpact();
    }
  }
  if (f != Feel.bad && app.pref('sounds')) {
    SystemSound.play(SystemSoundType.click);
  }
}
