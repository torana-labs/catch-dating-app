import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// An activity's style as the shared chip and avatar take it, for tests and
/// gallery pages that draw one of each activity.
extension ActivityStyleSamples on ActivityStyle {
  Color get deep => swatch.deep;
  Color get soft => swatch.soft;

  CatchChipData get chipData => CatchChipData(
    label: label,
    icon: glyph,
    accent: accent,
    deep: deep,
    soft: soft,
  );

  CatchAvatarColors get avatarColors =>
      CatchAvatarColors(accent: accent, deep: deep, soft: soft);
}
