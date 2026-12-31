import 'package:flutter/services.dart';

/// The light tick when a finger changes a choice that stays on screen: a
/// switch, a checkbox, a chip, a segment, a tab, a stepper or a picked value.
///
/// The kit's control calls it, once per change, so a screen never does. A
/// button, a row that opens something, typing, and a tap that changes nothing
/// stay still, as they do on the phone.
void catchSelectionHaptic() {
  HapticFeedback.selectionClick();
}

/// Medium-impact haptic for gesture-driven transitions (sheet reveals,
/// map snap, momentum-driven state changes).
void catchTransitionHaptic() {
  HapticFeedback.lightImpact();
}
