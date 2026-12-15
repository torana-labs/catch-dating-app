import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/semantic/catch_layout.dart';

/// Shared native/Flutter launch and authentication presentation geometry.
abstract final class CatchStartupTokens {
  // Host's mark is the transparent 224pt square generate_catch_icon.swift
  // draws, with the host wordmark centred in it: the glyphs start 29pt in and
  // their caps centre 112pt down. The native launch screen, Flutter startup
  // and sign-in all place that square so the glyphs sit in one brand band at
  // the top of the safe area, left-aligned to the page gutter, and nothing
  // moves between them. These values also own the generated native iOS launch
  // constraints (tool/branding/generate_native_brand_assets.dart).
  static const double hostStartupLogoExtent = 224.0;
  static const double hostStartupLogoGlyphInset = 29.0;
  static const double hostStartupBrandStageExtent =
      CatchSpacing.s12 + CatchSpacing.s2;
  static const double hostStartupLogoTopInset =
      (hostStartupBrandStageExtent - hostStartupLogoExtent) / 2;
  static const double hostStartupLogoLeadingInset =
      CatchSpacing.screenPx - hostStartupLogoGlyphInset;
  static const double startupLogoExtent = 96.0;
  static const double startupBrandStageExtent = 120.0;
  static const double startupLogoTopInset = CatchSpacing.s2;
  static const double startupIndicatorExtent = CatchSpacing.s7;
  static const double startupIndicatorOffsetY = 76.0;
  static const double authContentEntranceOffset = CatchSpacing.s8;

  /// The phone field's dial-code chip, centred in the field's height.
  static const double authCountryCodeChipHeight = CatchSpacing.s9;
  static const double authOtpDigitHeight = CatchLayout.controlCompactMinHeight;
  static const double authOtpDigitGap = CatchSpacing.s2;
}
