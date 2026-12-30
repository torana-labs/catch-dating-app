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

  // A pushed phone page's floating pieces: back, the title and the actions,
  // each on its own see-through capsule.

  /// A piece's height, and the width of a round one.
  static const double floatingExtent = CatchSpacing.s12;

  /// A piece's corner: round at one line, and still soft around two.
  static const double floatingRadius = floatingExtent / 2;

  /// Between two pieces.
  static const double floatingGap = CatchSpacing.s2;

  /// Beside the title or a label in its capsule.
  static const double floatingPadding = CatchSpacing.s4;

  /// Between the avatar and the edge of its capsule.
  static const double floatingAvatarInset =
      (floatingExtent - GeneratedCatchSizeTokens.avatarMd) / 2;

  /// Between the avatar and the title.
  static const double floatingAvatarGap = CatchSpacing.s2;

  /// How far below the bar the page takes to come back from the fade.
  static const double fadeTail = CatchSpacing.s4;

  /// How much of the bar itself the fade runs over: the end of its row, so only
  /// a hint of what passes shows through the pieces.
  static const double fadeOverlap = floatingExtent / 4 + compactPaddingBottom;

  /// How far the title has shrunk before its capsule starts to show.
  static const double capsuleStart = 0.6;

  /// The width a phone row takes when its actions share one capsule and its
  /// main action is solid. [title] is the title with whatever holds it,
  /// [others] what stands on its own before the capsule (a live badge),
  /// [grouped] the labels in the capsule beside [glyphs], and [main] the solid
  /// button, or null without one.
  static double groupedRowExtent({
    required double title,
    required bool leading,
    required int glyphs,
    required List<double> grouped,
    required double? main,
    List<double> others = const [],
  }) => [
    title,
    for (final other in others) floatingGap + other,
    if (leading) floatingExtent + floatingGap,
    if (glyphs > 0 || grouped.isNotEmpty)
      floatingGap + math.max(floatingExtent, glyphTargetExtent * glyphs),
    ...grouped,
    if (main != null) floatingGap + main,
  ].reduce((sum, width) => sum + width);

  /// A label [label] wide in a capsule or a solid button.
  static double pillExtent(double label) =>
      math.max(floatingExtent, label + floatingPadding * 2);

  // Policies.

  /// The text scale from which a pushed bar's title may take two lines.
  static const double titleWrapTextScale = 1.3;

  /// The expanded search field's share of the window, clamped to its sidebar
  /// and list-pane widths.
  static const double searchWidthRatio = 0.28;
}
