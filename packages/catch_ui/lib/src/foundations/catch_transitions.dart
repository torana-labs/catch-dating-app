import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Light tap-feedback haptic — used for button taps, filter toggles, and row
/// selections. Mirrors the Explore filter-rail pattern but is surface-agnostic.
void catchSelectionHaptic() {
  HapticFeedback.selectionClick();
}

/// Medium-impact haptic for gesture-driven transitions (sheet reveals,
/// map snap, momentum-driven state changes).
void catchTransitionHaptic() {
  HapticFeedback.lightImpact();
}

/// Ticks once when a tap has changed whether this piece is chosen: picked, or
/// taken out again. A tap that changes nothing is silent, and so is a choice
/// that changes by itself.
mixin CatchSelectionTick<T extends StatefulWidget> on State<T> {
  /// Whether [widget] is the chosen one; null where it is no choice.
  bool? chosenIn(T widget);

  var _tapped = false;

  /// [onTap], followed by the tick once it has changed the choice.
  VoidCallback? ticking(VoidCallback? onTap) => onTap == null
      ? null
      : () {
          _tapped = true;
          onTap();
          WidgetsBinding.instance.addPostFrameCallback((_) => _tapped = false);
        };

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_tapped || chosenIn(widget) == chosenIn(oldWidget)) return;
    _tapped = false;
    catchSelectionHaptic();
  }
}
