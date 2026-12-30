import 'package:flutter/painting.dart';

/// Colors a preview passes to a Catch UI component that takes them as data.
///
/// In the apps these come from an organizer or an event: an organizer's cover
/// palette, a host's accent, the photo behind an overlay. Widgetbook's
/// contract pages show the component with one fixed sample of each, so the
/// sample lives here with the other synthetic fixtures rather than in the
/// preview as a raw color.
abstract final class WidgetbookPaletteFixtures {
  /// A host accent for a celebration overlay's marks.
  static const Color celebrationAccent = Color(0xFFE4572E);

  /// A dark photo stand-in behind a celebration overlay.
  static const Color celebrationBackdrop = Color(0xFF3A3A3A);
}
