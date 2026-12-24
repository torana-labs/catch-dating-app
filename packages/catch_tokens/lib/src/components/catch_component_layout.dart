import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';
import 'package:catch_tokens/src/semantic/catch_layout.dart';
import 'package:catch_tokens/src/semantic/catch_platform_tokens.dart';

/// Geometry Catch UI's components compose from the spacing and stroke scales,
/// named so each component reads one value instead of doing token arithmetic.
abstract final class CatchComponentLayout {
  /// Below this width a metric section stacks its tiles in one column.
  static const double metricSectionMultiColumnMinWidth = 320;

  /// Where a notice's copy starts: past its icon and the gap after it.
  static const double noticeCopyInset =
      CatchLayout.noticeIconExtent + CatchSpacing.s3;

  /// A calendar day's mark dot sits just inside the day's lower edge.
  static const double calendarMarkBottomInset =
      CatchSpacing.micro6 - CatchStroke.hairline;

  /// The shortest a choice tile row card draws.
  static const double choiceTileMinHeight = CatchSpacing.s16 + CatchSpacing.s3;

  /// What an add tile takes above, below and beside its title: its padding,
  /// its plus and the gap under the plus.
  static const double choiceTileAddChrome =
      CatchSpacing.micro14 * 2 + CatchIconSize.lg + CatchSpacing.s1;

  /// The ring a selected choice tile's radio draws: 7 px of ink.
  static const double choiceTileSelectedRingWidth =
      CatchSpacing.micro6 + CatchStroke.hairline;

  /// The index row's rail line, centered under its 10 px marker.
  static const double indexRowLineInset =
      (CatchSpacing.micro10 - CatchStroke.focusRing) / 2;

  /// What a page tab adds around its measured label: its side padding and
  /// the hairline that separates it from the next tab.
  static const double pageTabChromeWidth =
      CatchSpacing.s3 * 2 + CatchStroke.hairline;

  /// The gap between toolbar controls, and between a toolbar button's icon
  /// and its label.
  static const double toolbarGap = CatchSpacing.s2;

  /// What a toolbar button adds around its measured label: its icon, the gap
  /// after it and its side padding.
  static const double toolbarButtonChromeWidth =
      CatchIconSize.md + toolbarGap + CatchSpacing.s3 * 2;

  /// How far a live marker's pulse spreads beyond the dot.
  static const double markerPulseSpread =
      CatchSpacing.micro6 + CatchStroke.hairline;

  /// The inset a dashed outline draws at, so its control-weight stroke stays
  /// inside the box it outlines.
  static const double dashedOutlineInset = CatchStroke.control / 2;

  /// The narrowest width at which a navigation viewport shows its directory
  /// and detail panes side by side.
  static const double navigationViewportSplitMinWidth =
      CatchLayout.workspaceDirectoryWidth + CatchLayout.workspaceDetailMinWidth;

  /// The draggable seam between a navigation viewport's panes: a column wide
  /// enough to grab, centered on the line where the panes meet.
  static const double navigationViewportDividerWidth = CatchSpacing.s3;

  /// How far a navigation viewport's divider reaches either side of its seam.
  static const double navigationViewportDividerHalfWidth =
      navigationViewportDividerWidth / 2;

  /// Between a page's floating action and what covers the bottom of the page:
  /// the shell's bar, the dock or the home indicator.
  static const double floatingActionGap = CatchSpacing.s4;

  /// Above and below a floating action's glyph and word.
  static const double floatingActionPadY = CatchSpacing.s2;

  /// The least height of a floating action's content, so the pill is a full
  /// tap target once [floatingActionPadY] is added above and below.
  static double get floatingActionContentMinHeight =>
      CatchPlatformTokens.minimumInteractiveExtent - floatingActionPadY * 2;

  /// The end padding of a search field that ends in its filter button. The
  /// field's surface already reserves its emphasis stroke, so the button sits
  /// exactly [CatchSpacing.s2] in from the field's edge.
  static const double searchFieldFilterInset =
      CatchSpacing.s2 - CatchStroke.emphasis;

  /// A search field's filter button around a [label] and a [count] that wide;
  /// a zero count draws none.
  static double searchFilterButtonWidth({
    required double label,
    required double count,
  }) =>
      CatchSpacing.s2 * 2 +
      CatchIconSize.sm +
      CatchSpacing.micro6 +
      label +
      (count > 0 ? CatchSpacing.micro6 + count : 0);
}
