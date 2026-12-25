import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:material_ui/material_ui.dart';

/// Static photo-grade tints for display-time UGC grading.
abstract final class CatchPhotoGradeColors {
  static const Color lightWarmShadow = Color(0x14C9542F);
  static const Color lightWarmHighlight = Color(0x0FF3C778);
  static const Color darkWarmShadow = Color(0x1FC9542F);
  static const Color darkWarmHighlight = Color(0x14F3C778);
}

abstract final class CatchWelcomeColors {
  static const Color reelMaskClear = Color(0x00FFFFFF);
  static const Color reelMaskOpaque = Color(0xFFFFFFFF);
  static const Color wordmarkBlank =
      GeneratedCatchActivityPigmentTokens.socialRun;
}
