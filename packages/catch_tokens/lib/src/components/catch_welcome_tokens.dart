import 'package:catch_tokens/src/primitives/catch_spacing.dart';

/// Geometry for the Welcome reel and the native splash it continues.
///
/// The native splash centres a [launchMarkExtent] square on the screen on
/// every platform (Android 12's splash icon size). The reel's line sits on
/// the same centre: its baseline is [welcomeLineBaselineBelowCenter] below
/// the screen's vertical centre, exactly where
/// `tool/branding/generate_catch_icon.swift` sets the `Outmore_` baseline in
/// the launch mark, so the mark can roll away as the reel's first row.
abstract final class CatchWelcomeTokens {
  /// The launch mark's square, in logical pixels, on every platform.
  static const double launchMarkExtent = 288.0;

  static const double welcomeMaxWidth = 430.0;

  /// The reel line's type size; the launch mark is drawn at the same size.
  static const double welcomeLineFontSize = 46.0;

  /// Tracking of the reel line, as a fraction of [welcomeLineFontSize].
  static const double welcomeLineTrackingEm = -0.03;

  /// Archivo weight of the reel line and the launch mark.
  static const double welcomeLineWeight = 760.0;

  /// Distance between reel rows, and between `Get` and the reel line.
  static const double welcomeReelRowHeight = 56.0;

  /// The reel line's baseline below the screen's vertical centre.
  static const double welcomeLineBaselineBelowCenter = 16.0;

  /// Baseline of a reel row inside its [welcomeReelRowHeight] box.
  static const double welcomeLineBaselineInRow =
      (welcomeReelRowHeight / 2) + welcomeLineBaselineBelowCenter;

  static const double welcomeReelMaxTextScale = 1.10;

  /// Space between the reel row's box and the body copy under it.
  static const double welcomeLineToBodyGap = CatchSpacing.s6;

  static const double welcomeBodyHorizontalPadding = CatchSpacing.s8;
  static const double welcomeButtonsHorizontalPadding = CatchSpacing.s6;
  static const double welcomeButtonsBottom = 30.0;
  static const double welcomeButtonGap = 10.0;
  static const double welcomeRevealOffsetY = 12.0;
}
