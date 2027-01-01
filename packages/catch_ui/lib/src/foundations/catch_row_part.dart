import 'package:flutter/widgets.dart';

/// A control that a row may end in: a switch, a checkbox, a stepper, an answer,
/// a menu or one plain icon.
abstract interface class CatchRowControl implements Widget {}

/// What may stand before a row's text: a picture or a marker.
abstract interface class CatchRowLead implements Widget {
  /// Its height, or null where it is no taller than the title's line.
  double? get leadExtent;
}
