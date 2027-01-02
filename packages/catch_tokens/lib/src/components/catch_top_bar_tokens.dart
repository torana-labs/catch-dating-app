import 'dart:math' as math;

import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/semantic/catch_layout.dart';

/// Exact component tokens for CatchTopBar (top bar review, 20 Dec 2026).
///
/// Every value the bar draws with is named here, even where two share a
/// number today, so one can move without the others. The bar's type comes
/// from its own roles in the token source: `titleTopBar`,
/// `labelTopBarContext` and `bodyTopBarStatus`.
abstract final class CatchTopBarTokens {
  // Controls: back, close, icons and labels, each in a bordered capsule.

  /// How tall every control is, on every bar, and how wide one icon is: alone
  /// in its capsule it makes a circle.
  static const double controlExtent = CatchSpacing.s12;

  /// A capsule's corner: round at one line, and still soft around two.
  static const double controlRadius = controlExtent / 2;

  /// The glyph inside every bar control.
  static const double glyphSize = CatchIconSize.row;

  /// Between two capsules.
  static const double controlGap = CatchSpacing.s2;

  /// Beside a label or the title in its capsule.
  static const double labelPadding = CatchSpacing.s4;

  /// Between an icon's own square and the label after it in one capsule.
  static const double labelPaddingAfterGlyph = CatchSpacing.s2;

  /// The chevron after a label that is the current choice, and its gap.
  static const double chevronSize = CatchIconSize.xs;
  static const double chevronGap = CatchSpacing.micro6;

  /// Between the avatar and the edge of its capsule.
  static const double avatarInset =
      (controlExtent - GeneratedCatchSizeTokens.avatarMd) / 2;

  /// Between the avatar and the title.
  static const double avatarGap = CatchSpacing.s2;

  // Rows.

  /// The tablet row every bar but a moment draws.
  static const double wideRowHeight = CatchLayout.topBarHeight;

  // Spacing.

  /// Above a phone bar's row, under the safe area.
  static const double compactPaddingTop = CatchSpacing.s2;

  /// Under a phone bar's row.
  static const double compactPaddingBottom = CatchSpacing.s2;

  /// A phone bar's one row of controls, with the room above and under it.
  static const double rowExtent =
      compactPaddingTop + controlExtent + compactPaddingBottom;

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

  // Measures: what a phone row needs, for a bar choosing how its labels show.

  /// A label [label] wide in its capsule, or in the one it shares with the
  /// icons before it.
  static double labelExtent(double label, {bool afterGlyph = false}) =>
      afterGlyph
      ? labelPaddingAfterGlyph + label + labelPadding
      : math.max(controlExtent, label + labelPadding * 2);

  /// The width a phone row takes to show its [title], with whatever holds it,
  /// whole beside back or close when [leading], and the [pieces] at its end.
  static double compactRowExtent({
    required double title,
    required bool leading,
    required Iterable<double> pieces,
  }) => [
    title,
    if (leading) controlExtent + controlGap,
    for (final piece in pieces) controlGap + piece,
  ].reduce((sum, width) => sum + width);

  // A phone page's title, and how it shrinks into the bar as the page scrolls.

  /// The bar title's size at the top of a page, painted from the same 20/600
  /// role so nothing lays out again as it shrinks.
  static const double largeTitleSize = 28;

  /// How far a page scrolls while its large title shrinks to the bar's size.
  static const double titleCollapseExtent = CatchSpacing.s11;

  /// How far the context line and the status line stand off a large title,
  /// into the bar's own padding.
  static const double largeTitleClearance = CatchSpacing.micro3;

  /// How far a page scrolls before the bar's ground shows whole.
  static const double groundFadeExtent = CatchSpacing.s2;

  /// The share of a page heading that goes under the bar before the bar starts
  /// to show its title.
  static const double titleRevealStart = 0.4;

  /// How far the bar's title rises into place as it shows.
  static const double titleRevealRise = CatchSpacing.s2;

  /// The see-through ground: how much of the page's ground it holds, and the
  /// blur of what passes under it.
  static const double glassFill = 0.72;
  static const double glassBlurSigma = 20;

  // The page fading out under a pushed phone page's pieces.

  /// How far below the bar the page takes to come back from the fade.
  static const double fadeTail = CatchSpacing.s4;

  /// How much of the bar itself the fade runs over: the end of its row, so only
  /// a hint of what passes shows through the pieces.
  static const double fadeOverlap = controlExtent / 4 + compactPaddingBottom;

  /// How far the title has shrunk before its capsule starts to show.
  static const double capsuleStart = 0.6;

  // Policies.

  /// The text scale from which a bar's title may take [largeTextTitleLines].
  static const double titleWrapTextScale = 1.3;

  /// How many lines a title may take at such a scale.
  static const int largeTextTitleLines = 4;

  /// The least of a long breadcrumb that is worth showing before the title.
  static const double breadcrumbMinWidth = CatchSpacing.s16;

  /// The expanded search field's share of the window, clamped to its sidebar
  /// and list-pane widths.
  static const double searchWidthRatio = 0.28;
}
