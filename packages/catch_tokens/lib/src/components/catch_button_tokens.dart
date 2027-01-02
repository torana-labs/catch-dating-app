import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/primitives/catch_radius.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';

/// Exact component tokens for CatchButton (UI blueprint D20, D22, D26).
///
/// One shape, two heights and one state model for every labelled action. The
/// web reads the same values as `--catch-button-*`.
abstract final class CatchButtonTokens {
  /// The widest a button fills its column, and the least it is beyond that.
  static const double fillMaxWidth = GeneratedCatchLayoutTokens.paneLane;
  static const double fillMinWidth = 200;

  /// Every button has 10 px corners ([CatchRadius.button]; owner decision
  /// 14 Dec 2026, amending D26).
  static const double radius = CatchRadius.button;

  /// On the page, in a block and in the dock.
  static const double largeHeight = CatchSpacing.s12;

  /// At the end of a row, in a notice and in a row of tools.
  static const double rowHeight = CatchSpacing.s9;
  static const double rowPaddingX = CatchSpacing.micro14;

  static const double largePaddingX = CatchSpacing.s5;

  /// The least a button that fills its width keeps beside a long label. A
  /// shorter label is centered, with more.
  static const double leastPaddingX = CatchSpacing.s3;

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
