import 'package:catch_tokens/generated/catch_design_tokens.g.dart';

/// Semantic opacity levels for component states and editorial visual effects.
abstract final class CatchOpacity {
  static const double visible = 1.0;
  static const double none = 0.0;
  static const double onFillMuted = 0.76;
  static const double avatarFallbackGlyph = 0.75;
  static const double ticketPerforationLine = 0.22;

  /// Filled-surface scrim for text/icons that need contrast on colored
  /// backgrounds — activity stamps, active date-marker text.
  static const double scrimFill = 0.72;

  /// Barely visible platform text field used behind custom OTP digit boxes.
  static const double hiddenInput = 0.01;

  /// Photo-obscuring avatar scrim.
  static const double avatarPhotoScrim = 0.16;

  /// Disabled control opacity for non-semantic fade states.
  static const double disabledControl = 0.40;

  /// A used or refunded ticket's QR code: still visible, plainly spent.
  static const double guestTicketSpentCode =
      GeneratedCatchOpacityTokens.guestTicketSpentCode;

  /// Shared notification palette blends, preserving the existing tone mix.
  static const double noticeFill = 0.08;
  static const double noticeIconFill = 0.16;
  static const double noticeBorder = 0.32;

  /// Translucent fill for floating icon-button chrome over photos and maps.
  static const double iconButtonFloatFill = 0.90;

  /// Surface fill for labelled floating pills over scrolling content.
  static const double floatingPillFill = 0.94;

  /// High-opacity blur fill for the floating iOS tab bar glass.
  static const double tabBarGlassFill = 0.93;

  /// Selected tab pill fill inside the bottom tab bar.
  static const double tabBarPillFill = 0.08;

  /// Pointer hover preview inside the bottom tab bar.
  static const double tabBarHoverFill = 0.06;

  /// Keyboard focus preview inside the bottom tab bar.
  static const double tabBarFocusFill = 0.10;

  /// Contact and drag preview inside the bottom tab bar.
  static const double tabBarPressedFill = 0.14;

  /// Very light tint for accent-color backgrounds (date pills, soft status
  /// pills).
  static const double subtleFill = 0.12;

  /// The ink shade behind a stat that sits on a format colour.
  static const double statOnColourFill = 0.08;

  /// Tone wash behind a tinted Callout (design-system color-mix 7%).
  static const double calloutFill = 0.07;

  // CoverStory (design-system components/explore/CoverStory) — the dark wow cover.
  static const double coverStoryGlow = 0.58;

  /// Soft warning-state fill.
  static const double warningFill = 0.14;

  /// Almost-clear image scrim stop for full-photo gradients.
  static const double photoScrimBarelyVisible = 0.05;

  /// Light image scrim stop for hero/photo gradients.
  static const double photoScrimLight = 0.10;

  /// Mid-light image scrim stop for hero/photo gradients.
  static const double photoScrimMedium = 0.16;

  /// Bottom-edge alpha for photo-frame scrims.
  static const double photoFrameEdge = 0.18;

  /// Hairline border on subtle-tint containers (date pills, soft badges).
  static const double subtleBorder = 0.22;

  /// Activity-art fallback icon opacity on photo-replacement surfaces.
  static const double fallbackArtworkIcon = 0.24;

  /// Pattern marks over activity artwork (EventBackdropImage); the website
  /// reads the same token as --catch-opacity-activity-artwork-pattern.
  static const double activityArtworkPattern =
      GeneratedCatchOpacityTokens.activityArtworkPattern;

  /// Activity glyph over activity artwork (EventBackdropImage); the website
  /// reads the same token as --catch-opacity-activity-artwork-glyph.
  static const double activityArtworkGlyph =
      GeneratedCatchOpacityTokens.activityArtworkGlyph;

  /// Muted border on medium-contrast component shells (activity stamps).
  static const double mutedBorder = 0.54;

  /// Disabled / muted content text.
  static const double mutedContent = 0.36;

  /// Gradient-stop band — muted background layer (action-card gradients).
  static const double gradientBand = 0.62;

  /// Dark-pill fill overlay — editorial status pill on the dark tone.
  static const double darkPillFill = 0.68;

  /// Confirm-dialog backdrop alpha from the implementation handoff.
  static const double confirmDialogScrim = 0.46;

  /// Muted copy/icon foreground on fixed dark overlay surfaces.
  static const double onDarkMuted = 0.70;

  /// Canonical light-fill badge treatment over dark, media, or art surfaces.
  static const double badgeOnDarkFill = 0.12;

  /// Canonical light hairline for badges over dark, media, or art surfaces.
  static const double badgeOnDarkBorder = 0.18;

  static const double activityAvatarPrint = 0.08;
  static const double activityAvatarInnerRule = 0.16;
  static const double activityAvatarDim = 0.20;
  static const double distanceRing = 0.28;
  static const double distanceRingLabelFill = 0.94;

  static const double mapUserLocationStroke = 0.92;
  static const double imageEditControlFill = 0.85;
  static const double locationPickerTopChromeFill = 0.94;
  static const double mapOverlayChromeFill = 0.92;

  /// Low-contrast inset treatment for boundaries between sibling field/list
  /// rows. Outer section rules keep the full `line` token.
  static const double fieldRowDivider = 0.38;

  /// Midpoint stop for bottom action scrims over scrolling page content or
  /// full-bleed media.
  static const double bottomActionScrim = 0.82;

  /// Hover overlay for buttons and tappable controls.
  static const double controlOverlayHover =
      GeneratedCatchOpacityTokens.controlOverlayHover;

  /// Pressed/splash overlay for buttons and tappable controls.
  static const double controlOverlayPressed = 0.08;

  /// Animated loading-dot sequence.
  static const List<double> loadingDotAlphas = <double>[0.4, 0.6, 0.8];

  /// Inactive page-dot opacity.
  static const double pageDotInactive = 0.90;

  /// Frosted white overlay border for icon marks on dark activity imagery.
  static const double lightOverlayBorder = 0.42;

  /// Club-cover fallback art overlay highlight.
  static const double organizerCoverHighlightOverlay = 0.10;

  /// Club-cover fallback art low scrim.
  static const double organizerCoverLowScrim = 0.04;

  /// Club-cover fallback location-chip fill.
  static const double organizerCoverChipFill = 0.72;

  /// Club-cover fallback pattern block overlay.
  static const double organizerCoverPatternBlock = 0.44;

  /// Club-cover fallback pattern line overlay.
  static const double organizerCoverPatternLine = 0.28;

  /// Club-cover fallback pattern dot overlay.
  static const double organizerCoverPatternDot = 0.50;

  /// Club-cover deterministic palette accent blend.
  static const double organizerCoverAccentBlend = 0.22;

  /// Club-cover deterministic palette deep blend.
  static const double organizerCoverDeepBlend = 0.18;

  /// Club-cover deterministic palette line.
  static const double organizerCoverPaletteLine = 0.30;

  /// Club-cover deterministic palette block.
  static const double organizerCoverPaletteBlock = 0.45;

  /// Event Success motif accent line opacity.
  static const double eventSuccessMotifAccent = 0.34;

  /// Portable Event Success marquee asset tint.
  static const double revealCinematicAssetTint = 0.48;

  /// Event Success reveal cinematic flash peak.
  static const double revealCinematicFlash = 0.62;

  /// Event Success reveal cinematic particle peak.
  static const double revealCinematicParticle = 0.70;

  /// Flagship profile hero scrim stops (design-system ProfileHero, at
  /// 0/45/78/100% → 0.14 / 0 / 0.34 / 0.74). Legible name/meta without crushing
  /// the portrait.
  static const double profileHeroScrimTop = 0.14;
  static const double profileHeroScrimMid = 0.34;
  static const double profileHeroScrimBottom = 0.74;

  /// Loading scrim over profile-photo upload slots.
  static const double photoUploadLoadingScrim = 0.45;
  static const double hostMediaStatusScrim = 0.88;

  /// Floating edit chrome over profile-photo slots.
  static const double photoSlotEditChrome = 0.85;

  /// Prompt chip scrim over profile-photo slots.
  static const double photoPromptScrim = 0.58;

  /// Floating delete chrome over profile-photo slots.
  static const double photoSlotDeleteChrome = 0.90;

  /// The barrier behind a modal sheet: the SDK's black54, which material_ui's
  /// lighter Material 3 scrim replaced.
  static const double sheetBarrier = 138 / 255;
}
