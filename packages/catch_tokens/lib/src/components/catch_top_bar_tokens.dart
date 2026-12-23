import 'dart:math' as math;

import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_radius.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/semantic/catch_layout.dart';
import 'package:catch_tokens/src/semantic/catch_platform_tokens.dart';

/// Exact component tokens for CatchTopBar (top bar review, 20 Dec 2026).
///
/// Every value the bar draws with is named here, even where two share a
/// number today, so one can move without the others. The bar's type comes
/// from its own roles in the token source: `titleTopBar`,
/// `labelTopBarContext` and `bodyTopBarStatus`.
abstract final class CatchTopBarTokens {
  // Controls.

  /// Back, close and icon actions on a solid bar: a bare glyph whose square is
  /// the touch target, with no fill or outline.
  static const double glyphControlExtent = CatchSpacing.s11;

  /// The glyph inside every bar control.
  static const double glyphSize = CatchIconSize.row;

  /// Back and icon actions over a photo: a translucent circle, so the glyph
  /// reads on any image. The touch target stays [glyphControlExtent].
  static const double mediaControlExtent = GeneratedCatchSizeTokens.controlMd;

  /// The media control's corner: a full circle.
  static const double mediaControlRadius = CatchRadius.pill;

  /// How far a leading glyph's touch target reaches into the gutter, so the
  /// glyph itself lines up with the body's edge. The target is the platform's
  /// minimum where that is larger than [glyphControlExtent].
  static double get leadingOpticalInset =>
      (math.max(
            glyphControlExtent,
            CatchPlatformTokens.minimumInteractiveExtent,
          ) -
          glyphSize) /
      2;

  // Rows.

  /// A phone bar's title row: one control tall, with or without controls.
  static const double compactRowMinHeight = glyphControlExtent;

  /// The tablet row every bar but a moment draws.
  static const double wideRowHeight = CatchLayout.topBarHeight;

  // Spacing.

  /// Above a phone bar's row, under the safe area.
  static const double compactPaddingTop = CatchSpacing.s2;

  /// Under a phone bar's row.
  static const double compactPaddingBottom = CatchSpacing.s2;

  /// Between the leading control and the titles.
  static const double leadingGap = CatchSpacing.s1;

  /// Between the titles and the trailing items.
  static const double trailingGap = CatchSpacing.s3;

  /// Between two trailing items.
  static const double trailingItemGap = CatchSpacing.s1;

  /// Before a text action's label; nothing follows it, so it ends on the
  /// page's content edge.
  static const double textActionPaddingStart = CatchSpacing.s3;

  /// Between the context line, the title and the status line.
  static const double titleStackGap = CatchSpacing.micro2;

  /// Between a wide row's breadcrumb, its separator and its title.
  static const double breadcrumbGap = CatchSpacing.s2;

  /// Between a step bar's row and its meter.
  static const double stepMeterGap = CatchSpacing.s2;

  /// Between a step meter's segments.
  static const double stepSegmentGap = CatchSpacing.s1;

  /// A step meter segment's thickness.
  static const double stepSegmentHeight = GeneratedCatchStrokeTokens.meterSm;

  /// Under the view switcher in a bar's navigation slot.
  static const double navigationPaddingBottom = CatchSpacing.s3;

  // Measures: what a phone row needs, for a bar choosing how its text
  // actions show.

  /// One glyph's touch target.
  static double get glyphTargetExtent => math.max(
    glyphControlExtent,
    CatchPlatformTokens.minimumInteractiveExtent,
  );

  /// A text action whose label is [label] wide.
  static double textActionExtent(double label) => math.max(
    CatchPlatformTokens.minimumInteractiveExtent,
    textActionPaddingStart + label,
  );

  /// The width a phone row takes to show its [title] whole beside [glyphs]
  /// toolbar glyphs and the [others], each as wide as it says.
  static double compactRowExtent({
    required double title,
    required bool leading,
    required int glyphs,
    required List<double> others,
  }) {
    final items = glyphs + others.length;
    return [
      title,
      if (leading) glyphTargetExtent + leadingGap,
      if (items > 0) trailingGap + trailingItemGap * (items - 1),
      glyphTargetExtent * glyphs,
      ...others,
    ].reduce((sum, width) => sum + width);
  }

  // Policies.

  /// The text scale from which a pushed bar's title may take two lines.
  static const double titleWrapTextScale = 1.3;

  /// The expanded search field's share of the window, clamped to its sidebar
  /// and list-pane widths.
  static const double searchWidthRatio = 0.28;
}
