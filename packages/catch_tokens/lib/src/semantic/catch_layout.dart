import 'dart:math' as math;

import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/components/catch_button_tokens.dart';
import 'package:catch_tokens/src/components/catch_field_tokens.dart';
import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';
import 'package:material_ui/material_ui.dart';

abstract final class CatchLayout {
  /// Center full-bleed page bodies in a width-clamped [ConstrainedBox].
  static const double maxContentWidth = 600;

  /// One step of a flow on a wide window: the reading lane with the phone's
  /// margins on both sides.
  static const double stepColumnWidth =
      maxContentWidth + pageBodyHorizontalGutters;

  /// A leaf remains usable before another navigation ancestor is revealed.
  static const double workspaceDetailMinWidth = 360;

  /// An ancestor editor retains its reading lane when a child is visible.
  static const double workspaceEditorWidth = maxContentWidth;

  static const double pageBodyHorizontalGutters = CatchSpacing.screenPx * 2;

  /// Confirm-dialog max card width from the implementation handoff.
  static const double confirmDialogMaxWidth = 320.0;

  /// Full-screen confirm-dialog inset from the implementation handoff.
  static const double confirmDialogInset = CatchSpacing.s7;

  // The expanded club title is set in the S display step (D19): 30px at 1.05.

  // Standard (photo) hero title — condensed poster cut, design-system EventHero.

  static const double badgeMdDotExtent =
      CatchSpacing.micro6 + CatchStroke.hairline;
  static const double personAvatarInitialsScale = 0.34;
  // A label rectangle stays inside the circular frame, including its corners.
  static const double avatarLabelContentScale = 0.7;
  static const double distanceRingDefaultSize = 170.0;
  static const double distanceRingStrokeWidth = 1.2;
  static const double fieldRowTextLaneInset = CatchFieldTokens.textLaneInset;
  static const double searchFieldIconSize = 15.0;
  static const double searchFieldIconGap = 10.0;
  static const double searchFieldClearSize = 32.0;
  static const double searchFieldClearIconSize = 16.0;
  static const double menuRowMinHeight = 56.0;
  static const double menuRowVerticalPadding = 10.0;
  static const double menuRowGap = 12.0;
  static const double menuRowIconSize = 20.0;
  static const double menuRowCheckSize = 16.0;
  static const double menuViewportInset = CatchSpacing.s4;

  /// Between a menu and the control it opened from, above or below.
  static const double menuAnchorGap = CatchSpacing.s1;
  static const double controlCompactMinHeight =
      CatchSpacing.s12 + CatchSpacing.s1;
  static const double controlMdMinHeight = CatchSpacing.s12 + CatchSpacing.s2;
  static const double noticeTitleMessageGap = CatchSpacing.micro2;
  static const double countBadgeMinExtent = 17.0;
  static const double countBadgeHorizontalPadding = CatchSpacing.s1;
  static const double countBadgeVerticalPadding = CatchStroke.hairline;
  static const double countBadgeBorderWidth = CatchStroke.underline;

  static double countBadgeWidth(double textWidth) {
    final padded = textWidth + countBadgeHorizontalPadding * 2;
    return (padded < countBadgeMinExtent ? countBadgeMinExtent : padded) +
        countBadgeBorderWidth * 2;
  }

  static const double countPillIconSize =
      CatchIconSize.sm + CatchSpacing.micro2;
  static const double personPolaroidRadius = CatchSpacing.micro6;
  static const double personPolaroidMediaRadius = CatchSpacing.micro3;
  // Shared roster board (design-system components/hosting/RosterBoard).

  static const int actionMenuMaxItems = 5;
  static const double actionMenuWidth = 280.0;

  static double menuWidthFor({
    required double preferredWidth,
    required double viewportWidth,
  }) => math.min(
    preferredWidth,
    math.max(0, viewportWidth - (menuViewportInset * 2)),
  );

  static double menuMaxHeightFor(double viewportHeight) {
    final totalInset = menuViewportInset * 2;
    return viewportHeight > totalInset
        ? viewportHeight - totalInset
        : double.infinity;
  }

  static double actionMenuAlignmentXFor(double menuWidth) =>
      -(menuWidth - iconButtonSize);

  /// The pencil on an avatar that changes its picture, and how far it hangs
  /// over the corner.
  static const double avatarEditBadgeExtent = 24.0;
  static const double avatarEditBadgeOverhang = CatchSpacing.s1;
  static const double eventHeroBackdropIconSize = 220.0;
  // JourneySteps (design-system components/events/JourneySteps) — numbered
  // node-rail sequence shared by the first-run dashboard and onboarding.
  static const double journeyStepsIndexColumnWidth = 30.0;
  static const double journeyStepsRailColumnWidth = 20.0;
  static const double journeyStepsNodeExtent = 11.0;
  // CoverStory (design-system components/explore/CoverStory).
  // "Your hosts" HostCard (design-system components/events/HostCard).

  /// The white square of a QR code someone holds a phone up to: the code is
  /// 168 wide and its empty edge 16.
  static const double qrImageExtent = 200.0;

  /// The QR code on a guest's ticket, as `@catch/web-ui` draws it.
  static const double guestTicketQrExtent =
      GeneratedCatchLayoutTokens.guestTicketQrExtent;
  static const double errorIconExtent = CatchSpacing.s16;
  static const double errorIconSize = 30.0;
  static const double iconButtonSize = CatchSpacing.s11;
  static const double iconButtonNavSize = CatchSpacing.s11;
  static const double iconButtonGlyphScale = 0.44;
  static const double iosPickerHeight = 216.0;
  static const double iosPickerToolbarHeight = 52.0;
  static const double iosPickerTitleSidePadding = 96.0;
  static const double noticeMaxWidth = 520.0;

  /// A card floating over a map keeps a phone's width, so the map leads.
  static const double mapCardMaxWidth = 380.0;

  /// How wide what floats over a map may run in a [window]: all of a phone, and
  /// a phone's width at the reading side of anything wider, so the map leads.
  /// [margin] is what it keeps from both of a phone's sides.
  static double mapCardWidthIn(double window, {double margin = 0}) =>
      window < maxContentWidth ? window - margin * 2 : mapCardMaxWidth;
  static const double noticeIconExtent = CatchSpacing.s9;
  static const double otpDigitHeight = CatchSpacing.s16;
  static const double otpDigitGap = CatchSpacing.micro10;
  static const double otpCaretWidth = 2.0;
  static const double otpCaretHeight = CatchSpacing.s6;
  static const double sheetGrabberWidth = CatchSpacing.s10;
  static const double sheetGrabberHeight = CatchSpacing.s1;
  static const double sheetTopPadding = CatchSpacing.s2;
  static const double sheetHorizontalPadding = CatchSpacing.screenPx;
  static const double sheetBottomPadding = CatchSpacing.s5;

  /// Visual breathing room retained above any physical or keyboard obstruction.
  static const double sheetBottomSafeAreaGap = CatchSpacing.s4;
  static const double sheetGrabberBottomMargin = CatchSpacing.s4;
  static const double sheetHeaderBodyGap = CatchSpacing.s4;

  /// Between a sheet's content and the button under it. Longer content fades
  /// out over it, as a page does above its dock.
  static const double sheetFooterGap = CatchSpacing.s4;

  /// The least height a sheet needs, at the usual text size, to keep its
  /// button in view while the rest scrolls. Under it, as on a phone held
  /// sideways with the keyboard open, the button scrolls with the rest.
  static const double sheetPinnedFooterMinHeight = 240.0;
  static const double sheetViewportMaxHeightFraction = 0.9;
  static const double avatarIdentityExtent = 64.0;
  static const double tabBarExtent = 64.0;
  static const double tabBarBlurSigma = 10.0;
  static const double tabBarHorizontalPadding = CatchSpacing.s3;
  static const double tabBarFloatingContentHorizontalPadding = CatchSpacing.s3;
  static const double tabBarFloatingHorizontalInset = CatchSpacing.s4;
  static const double tabBarFloatingBottomInset = CatchSpacing.s3;
  static const double tabBarCompactItemExtent = 48.0;
  static const double tabBarMinimumTapExtent = tabBarCompactItemExtent;
  // The icon box owns a small amount of transparent badge clearance. These
  // asymmetric geometric insets produce equal optical pill padding.
  static const double tabBarIconBoxExtent = 30.0;
  // The system bottom bar: every destination labelled under its icon, the
  // selected icon on a 56 by 32 pill, centred in the bar over a 16 px label
  // line 4 px below.
  static const double tabBarIconPillWidth = 56.0;
  static const double tabBarIconPillHeight = 32.0;
  static const double tabBarLabelLine = 16.0;
  static const double tabBarIconLabelGap = 4.0;
  static const double tabBarLabelFontSize = 12.0;
  static const double tabBarLabelMaxTextScale = 1.3;
  static const double tabBarLabelLineHeight =
      tabBarLabelLine / tabBarLabelFontSize;
  static const double tabBarIconPillTop =
      (tabBarExtent -
          tabBarIconPillHeight -
          tabBarIconLabelGap -
          tabBarLabelLine) /
      2;
  static const double tabBarIconSize = 22.0;
  static const double tabBarDragHysteresis = CatchSpacing.s2;
  static const double tabBarDragCancelSlop = CatchSpacing.s6;
  static const double tabBarDragBottomLimit =
      tabBarExtent + tabBarDragCancelSlop;
  static const double workspaceDirectoryWidth = 360.0;

  static const double topBarHeight = 56.0;

  /// A chip inside its outline: with it, as tall as a button of a row of tools.
  static const double chipContentMinHeight =
      CatchButtonTokens.rowHeight - CatchStroke.hairline * 2;

  /// The label line, and the bar, at the label's capped text scale: larger
  /// text grows them instead of spilling out.
  static double tabBarLabelLineFor(double labelScale) =>
      tabBarLabelLine * math.max(1.0, labelScale);
  static double tabBarExtentFor(double labelScale) =>
      tabBarExtent + tabBarLabelLineFor(labelScale) - tabBarLabelLine;
  static double tabBarReservedBottomInset(
    double bottomSafeArea, {
    double labelScale = 1,
  }) =>
      tabBarExtentFor(labelScale) + tabBarFloatingBottomInset + bottomSafeArea;

  static double tabBarFloatingHorizontalInsetFor(double textScale) =>
      textScale >= 1.6 ? 0 : tabBarFloatingHorizontalInset;

  static double tabBarContentHorizontalPaddingFor(double textScale) =>
      textScale >= 1.6
      ? CatchSpacing.s1
      : tabBarFloatingContentHorizontalPadding;

  static double distanceRingAvailableDiameterFor(Size viewport) {
    final shortestSide = viewport.width < viewport.height
        ? viewport.width
        : viewport.height;
    return shortestSide * 0.9;
  }

  // Tracks the card's 16:10 media (width*10/16) + the ticket stub/divider budget,
  // so rail height follows card width and can't drift. (A prior fixed 352 assumed
  // a 136px media and overflowed once the media became aspect-ratio-driven via
  // LayoutBuilder; 216 = divider + the 2-line stub headroom the old rail reserved.)
  static const double eventActivityStampExtent = 42.0;
  static const double eventActivityStampIconSize = 22.0;
  static const double recommendationRailItemMinWidth = 280.0;
  static const double chatBubbleMaxWidthFraction = 0.78;
  static const double chatBubbleMaxWidth = 520.0;
  static const double chatShareCardWidth = 360.0;
  static const double chatShareCardAspectRatio = 4 / 5;
  static const double chatShareCardPixelRatio = 3.0;
  static const int chatShareCardMaxMessages = 3;
  static const double richShareCardWidth = 360.0;
  static const double richShareCardAspectRatio = 4 / 5;
  static const double richShareCardPixelRatio = 3.0;
  static const double richShareCardHeaderIconExtent = 40.0;
  static const int richShareCardMaxTags = 3;
  static const double eventTicketDividerHeight = 20.0;
  static const double ticketNotchRadius = 10.0;
  static const double ticketPerforationInset =
      ticketNotchRadius + CatchSpacing.s2;

  static const double profilePhotoEditorBoundaryMargin = 160.0;

  /// The format's glyph in the corner of a cover with no photo.
  static const double activityCoverGlyphExtent = 132.0;

  /// The date tile that leads an event's row.
  static const double dateTileWidth = 56.0;

  /// A stat tile's least height, so a row of them lines up.
  static const double metricTileMinHeight = 118.0;

  /// The widest a centered sentence runs before it is hard to read.
  static const double stateMessageMaxWidth = 420.0;

  /// The tile behind a lone icon, and the icon in it.
  static const double iconTileExtent = 42.0;
  static const double iconTileGlyphExtent = 21.0;

  /// The widest a place's name runs on a map.
  static const double mapMarkerLabelMaxWidth = 160.0;

  /// An editor's step list, the system's default `--pane-steps`.
  static const double editorStepsWidth = 200.0;

  /// The track of Apple's own switch.
  static const double appleSwitchTrackWidth = 51.0;

  /// The chevron at a row's end once its clear space is trimmed.
  static const double disclosureWidth = 13.0;
}
