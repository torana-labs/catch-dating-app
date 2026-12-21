import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/painting.dart';

/// Colors a preview passes to a Catch UI component that takes them as data.
///
/// In the apps these come from an organizer or an event: an organizer's cover
/// palette, a host's accent, the photo behind an overlay. Widgetbook's
/// contract pages show the component with one fixed sample of each, so the
/// sample lives here with the other synthetic fixtures rather than in the
/// preview as a raw color.
abstract final class WidgetbookPaletteFixtures {
  /// A host accent, the terracotta an organizer cover palette derives from.
  static const Color patternCoverAccent = Color(0xFFB4532A);

  /// The cover palette an organizer with [patternCoverAccent] gets.
  static const CatchPatternCoverColors patternCover = CatchPatternCoverColors(
    start: Color(0xFFF1E2D3),
    end: Color(0xFFD7B394),
    line: Color(0x80B4532A),
    block: Color(0x2EB4532A),
    accent: patternCoverAccent,
  );

  /// The location mark's fill and border over that cover.
  static const Color patternCoverMarkFill = Color(0xE6FFFFFF);
  static const Color patternCoverMarkBorder = Color(0x52B4532A);

  /// A host accent for a celebration overlay's marks.
  static const Color celebrationAccent = Color(0xFFE4572E);

  /// A dark photo stand-in behind a celebration overlay.
  static const Color celebrationBackdrop = Color(0xFF3A3A3A);
}
