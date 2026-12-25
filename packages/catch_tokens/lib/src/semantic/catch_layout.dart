import 'dart:math' as math;

import 'package:catch_tokens/src/components/catch_field_tokens.dart';
import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_radius.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';
import 'package:material_ui/material_ui.dart';

abstract final class CatchLayout {
  /// Center full-bleed page bodies in a width-clamped [ConstrainedBox].
  static const double maxContentWidth = 600;

  /// A leaf remains usable before another navigation ancestor is revealed.
  static const double workspaceDetailMinWidth = 360;

  /// An ancestor editor retains its reading lane when a child is visible.
  static const double workspaceEditorWidth = maxContentWidth;

  static const double maxContentWithDockHeight =
      maxContentWidth + CatchSpacing.s16;
  static const double pageBodyHorizontalGutters = CatchSpacing.screenPx * 2;
  static const double screenPageMaxExtent =
      maxContentWidth + pageBodyHorizontalGutters;

  /// Confirm-dialog max card width from the implementation handoff.
  static const double confirmDialogMaxWidth = 320.0;

  /// Full-screen confirm-dialog inset from the implementation handoff.
  static const double confirmDialogInset = CatchSpacing.s7;

  /// Shared horizontal gutter for detail screens with sliver-native content.
  static const double detailScreenHorizontalPadding = CatchSpacing.s5;

  /// First content offset after a detail hero or pinned header.
  static const double detailScreenTopPadding = CatchSpacing.s3;

  /// Bottom breathing room inside sliver-native detail sections.
  static const double detailScreenBottomPadding = CatchSpacing.s6;

  /// Shared inset for club interaction media on list tiles and detail headers.
  static const double organizerInteractionMediaInset = CatchSpacing.s3;
  static const EdgeInsets organizerInteractionMediaPadding = EdgeInsets.all(
    organizerInteractionMediaInset,
  );

  static const double organizerDetailHeroNoCoverPhoneHeight = 220.0;
  static const double organizerDetailHeroTitleTopPadding = CatchSpacing.s3;
  static const double organizerDetailHeroTitleBottomPadding = CatchSpacing.s3;
  static const double organizerDetailHeroTitleLocationGap = CatchSpacing.s2;
  // The expanded club title is set in the S display step (D19): 30px at 1.05.
  static const double organizerDetailHeroExpandedTitleSize = 30.0;
  static const double organizerDetailHeroExpandedTitleLineHeight = 1.05;
  static const double organizerDetailHeroLocationLineExtent = 24.0;
  static const double organizerDetailHeroCaptionSlack = CatchSpacing.s1;
  static const double organizerDetailHeroCaptionExtent =
      organizerDetailHeroTitleTopPadding +
      (organizerDetailHeroExpandedTitleSize *
          organizerDetailHeroExpandedTitleLineHeight *
          2) +
      organizerDetailHeroTitleLocationGap +
      organizerDetailHeroLocationLineExtent +
      organizerDetailHeroTitleBottomPadding +
      organizerDetailHeroCaptionSlack;

  static const double eventDetailHeroTicketWideHeight = 360.0;
  static const double ticketHeroCompactHeightThreshold = 360.0;
  static const double ticketHeroVisualCompactRatio = 0.48;
  static const double ticketHeroVisualExpandedRatio = 0.62;
  static const double ticketHeroVisualMinHeight = 96.0;
  static const double ticketHeroVisualMaxHeight = 290.0;
  // Standard (photo) hero title — condensed poster cut, design-system EventHero.

  static const double celebrationPaperTopPadding =
      CatchSpacing.s12 + CatchSpacing.s6;
  static const double celebrationPaperBottomPadding = CatchSpacing.s6;
  static const double badgeMdDotExtent =
      CatchSpacing.micro6 + CatchStroke.hairline;
  static const double badgeActionHeight = 33.0;
  static const double badgeActionIconSize = 15.0;
  static const double activityAvatarInitialsScale = 0.32;
  static const double personAvatarInitialsScale = 0.34;
  static const double avatarCountFontScale = 0.30;
  static const double avatarVeilGlyphScale = 0.38;
  static const double avatarObscuringBlurSigma = 3.5;
  static const double avatarObscuringScale = 1.16;
  // A label rectangle stays inside the circular frame, including its corners.
  static const double avatarLabelContentScale = 0.7;
  static const double activityAvatarGradientRotationDegrees = 150.0;
  static const double activityAvatarTextureStrokeWidth = 2.0;
  static const double activityAvatarTextureStride = 13.0;
  static const double activityMapPinRestingSize = 26.0;
  static const double activityMapPinSelectedSize = 38.0;
  static const double activityMapPinFlagMaxWidth = 180.0;
  static const double distanceRingDefaultSize = 170.0;
  static const double distanceRingStrokeWidth = 1.2;
  static const double distanceRingLabelOverhang = 10.0;
  static const double distanceRingLabelHorizontal = 9.0;
  static const double activityArtDefaultHeight = 180.0;
  static const double fieldRowVerticalPadding =
      CatchFieldTokens.rowVerticalPadding;
  static const double fieldRowTextLaneInset = CatchFieldTokens.textLaneInset;
  static const double fieldTrailingValueMaxWidth =
      CatchFieldTokens.trailingValueMaxWidth;
  static const double searchFieldIconSize = 15.0;
  static const double searchFieldIconGap = 10.0;
  static const double searchFieldClearSize = 32.0;
  static const double searchFieldClearIconSize = 16.0;
  static const double toggleTrackWidth = 46.0;
  static const double toggleTrackHeight = 28.0;
  static const double toggleKnobExtent = 22.0;
  static const double toggleTrackPadding = CatchSpacing.micro3;
  static const double menuRowMinHeight = 56.0;
  static const double menuRowVerticalPadding = 10.0;
  static const double menuRowGap = 12.0;
  static const double menuRowIconSize = 20.0;
  static const double menuRowCheckSize = 16.0;
  static const double menuViewportInset = CatchSpacing.s4;
  static const double activityChipIconSize = 15.0;
  static const double activityChipIconGap = 7.0;
  static const double bottomActionHorizontalPadding = CatchSpacing.screenPx;
  static const double bottomActionMinimumBottomPadding = CatchSpacing.micro18;
  static const double bottomActionBlurSigma = 10.0;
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
  static const double posterRadius = CatchSpacing.micro6;
  static const double posterMediaRadius = CatchSpacing.micro3;
  static const double posterMinimalMediaHeight = 104.0;
  static const double personPolaroidRadius = CatchSpacing.micro6;
  static const double personPolaroidMediaRadius = CatchSpacing.micro3;
  static const double eventTypeIndexRowHeight = 66.0;
  static const double eventTypeBrowseBottomPadding = 84.0;
  static const double photoSlotDeleteExtent = CatchSpacing.s7;
  static const double photoSlotDeleteControlInset = 34.0;
  static const double hostMediaThumbnailExtent = 88;
  static const double hostMediaCoverMaxWidth = 540;
  static const double hostMediaWideGridBreakpoint = 720;
  static const double countryCodeSelectorWidth = 136.0;
  static const double analyticsMetricPreviewWidth = 220.0;
  // Shared roster board (design-system components/hosting/RosterBoard).
  static const double chatListAvatarExtent = CatchSpacing.s11;
  static const double chatListTextGap = CatchSpacing.s3;

  static const double horizontalRailHeight = 92.0;
  static const int actionMenuMaxItems = 5;
  static const double actionMenuWidth = 280.0;
  static const double selectionMenuWidth = 360.0;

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
  static const double avatarStatusDotExtent = 9.0;
  static const double eventHeroBackdropIconSize = 220.0;
  static const double eventThumbnailBackdropIconSize =
      CatchSpacing.s16 * 2 + CatchSpacing.s4;
  static const double eventHeroBadgeExtent = 56.0;
  // JourneySteps (design-system components/events/JourneySteps) — numbered
  // node-rail sequence shared by the first-run dashboard and onboarding.
  static const double journeyStepsIndexColumnWidth = 30.0;
  static const double journeyStepsRailColumnWidth = 20.0;
  static const double journeyStepsNodeExtent = 11.0;
  // CoverStory (design-system components/explore/CoverStory).
  // "Your hosts" HostCard (design-system components/events/HostCard).
  static const double eventSuccessVenueQrExtent = 168.0;

  /// The QR code on a guest's ticket, as `@catch/web-ui` draws it.
  static const double guestTicketQrExtent = 104.0;
  static const double errorIconExtent = CatchSpacing.s16;
  static const double errorIconSize = 30.0;
  static const double iconButtonSize = CatchSpacing.s11;
  static const double iconButtonNavSize = CatchSpacing.s11;
  static const double iconButtonGlyphScale = 0.44;
  static const double iosPickerHeight = 216.0;
  static const double iosPickerToolbarHeight = 52.0;
  static const double iosPickerTitleSidePadding = 96.0;
  static const double noticeMaxWidth = 520.0;
  static const double noticeIconExtent = CatchSpacing.s9;

  /// Available strip width (after page gutters) needed for inline actions.
  static const double statusStripInlineMinWidth = 320;
  static const double otpDigitHeight = CatchSpacing.s16;
  static const double otpDigitGap = CatchSpacing.micro10;
  static const double otpCaretWidth = 2.0;
  static const double otpCaretHeight = CatchSpacing.s6;
  static const double pageDotSelectedWidth = 22.0;
  static const double pageDotExtent = CatchSpacing.micro6;
  static const double sheetGrabberWidth = CatchSpacing.s10;
  static const double sheetGrabberHeight = CatchSpacing.s1;
  static const double sheetTopPadding = CatchSpacing.micro10;
  static const double sheetHorizontalPadding = 22.0;
  static const double sheetBottomPadding = 26.0;

  /// Visual breathing room retained above any physical or keyboard obstruction.
  static const double sheetBottomSafeAreaGap = CatchSpacing.s4;
  static const double sheetTopRadius = 26.0;
  static const double sheetBottomRadius = 30.0;
  static const double sheetGrabberBottomMargin = CatchSpacing.s4;
  static const double sheetHeaderBodyGap = CatchSpacing.micro18;
  static const double sheetHeaderGap = CatchSpacing.s3;
  static const double sheetGlyphTileSize = CatchSpacing.s11;
  static const double sheetGlyphTileRadius = CatchSpacing.s3;
  static const double sheetGlyphIconSize = 22.0;
  static const double sheetViewportMaxHeightFraction = 0.9;
  static const double skeletonCardHeight = 120.0;
  static const double skeletonTextHeight = CatchIconSize.sm;
  static const double skeletonCircleExtent = CatchSpacing.s12;
  static const double avatarRowExtent = 42.0;
  static const double avatarIdentityExtent = 64.0;
  static const double tabBarExtent = 64.0;
  static const double tabBarBlurSigma = 10.0;
  static const double tabBarHorizontalPadding = CatchSpacing.s3;
  static const double tabBarFloatingContentHorizontalPadding = CatchSpacing.s3;
  static const double tabBarFloatingHorizontalInset = CatchSpacing.s4;
  static const double tabBarFloatingBottomInset = CatchSpacing.s3;
  static const double tabBarCompactItemExtent = 48.0;
  static const double tabBarMinimumTapExtent = tabBarCompactItemExtent;
  static const double tabBarMinimumSelectedExtent = 88.0;
  static const double tabBarIndicatorExtent = 48.0;
  // The icon box owns a small amount of transparent badge clearance. These
  // asymmetric geometric insets produce equal optical pill padding.
  static const double tabBarPillLeadingPadding = CatchSpacing.s2;
  static const double tabBarPillTrailingPadding = CatchSpacing.s3;
  static const double tabBarLabelGap = CatchSpacing.micro6;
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

  static const double hostMessagingSendsMaxContentWidth = 840.0;
  static const double appShellRailItemMinHeight = 64.0;
  static const double appShellSidebarItemMinHeight = 48.0;
  static const double tabRailHeight = 44.0;

  /// Leading glyph plus its readable separation inside an option label.
  static double get optionGroupIconSlotExtent =>
      CatchIconSize.sm + CatchSpacing.s2;
  static const double topBarHeight = 56.0;
  static const double topBarLargeHeight = 104.0;
  static const double hostRosterDrawerMaxWidth = 440.0;
  static const double hostRosterDrawerHandleWidth = 48.0;
  static const double hostRosterDrawerHandleHeight = 88.0;
  static const double topBarCollapsedFadeExtent = 72.0;
  static const double topBarCompactSearchBottomHeight = 68.0;
  static const double topBarTrailingMaxRatio = 0.58;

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

  static const double exploreTicketRailCardWidth = 336.0;
  // Tracks the card's 16:10 media (width*10/16) + the ticket stub/divider budget,
  // so rail height follows card width and can't drift. (A prior fixed 352 assumed
  // a 136px media and overflowed once the media became aspect-ratio-driven via
  // LayoutBuilder; 216 = divider + the 2-line stub headroom the old rail reserved.)
  static const double eventActivityStampExtent = 42.0;
  static const double eventActivityStampIconSize = 22.0;
  static const double recommendationRailItemMinWidth = 280.0;
  static const double eventInfoTileExtent = 44.0;
  static const double appShellNavigationBadgeWidth = 38.0;
  static const double appShellNavigationBadgeHeight = 30.0;
  static const double afterglowBeatSlideOffset = 14.0;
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
  static const double ticketNotchDepth = 8.0;

  /// Center of the perforation below a ticket's media region.
  static double ticketNotchCenterY(double mediaHeight) =>
      mediaHeight + eventTicketDividerHeight / 2;
  static const double skeletonTextShortWidth = 64.0;
  static const double skeletonTextTitleWidth = 132.0;
  static const double profilePhotoEditorBoundaryMargin = 160.0;
}
