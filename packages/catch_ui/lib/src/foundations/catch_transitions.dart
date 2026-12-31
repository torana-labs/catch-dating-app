import 'package:flutter/services.dart';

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
