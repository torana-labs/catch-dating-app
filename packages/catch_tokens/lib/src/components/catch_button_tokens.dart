import 'package:catch_tokens/src/primitives/catch_radius.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';
import 'package:catch_tokens/src/semantic/catch_platform_tokens.dart';

/// Exact component tokens for CatchButton (UI blueprint D20, D22, D26).
///
/// One shape, three heights and one state model for every labelled action.
/// The web reads the same values as `--catch-button-*`.
abstract final class CatchButtonTokens {
  /// Every button has 10 px corners ([CatchRadius.button]; owner decision
  /// 14 Dec 2026, amending D26).
  static const double radius = CatchRadius.button;

  static const double largeHeight = CatchSpacing.s12;
  static const double mediumHeight = CatchSpacing.s10;
  static const double smallHeight = CatchSpacing.s8;

  /// The quiet chip at the end of a list row.
  static const double rowHeight = CatchSpacing.s9;
  static const double rowPaddingX = CatchSpacing.micro14;

  /// The clear part of the row chip's tap target above and below it.
  static double get rowTargetSlack =>
      (CatchPlatformTokens.minimumInteractiveExtent - rowHeight) / 2;

  static const double largePaddingX = CatchSpacing.s5;
  static const double mediumPaddingX = CatchSpacing.s4;
  static const double smallPaddingX = CatchSpacing.s3;

  /// Label-colour overlays painted over the fill.
  static const double hoverFilledAlpha = 0.08;
  static const double hoverOutlineAlpha = 0.05;
  static const double pressedAlpha = 0.14;

  /// Press feedback; skipped when the platform asks for reduced motion.
  static const double pressedScale = 0.97;

  static const double disabledOpacity = 0.4;

  /// Keyboard focus ring, drawn outside the button so focus never moves layout.
  static const double focusRingWidth = CatchStroke.focusRing;
  static const double focusRingOffset = CatchSpacing.micro2;
  static const double focusRingOutset = focusRingOffset + focusRingWidth;
}
