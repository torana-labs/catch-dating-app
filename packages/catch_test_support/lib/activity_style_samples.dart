import 'package:catch_platform/theme/activity_palette.dart';
import 'package:material_ui/material_ui.dart';

/// An activity's deep and soft colors, for gallery pages that draw one of
/// each activity.
extension ActivityStyleSamples on ActivityStyle {
  Color get deep => swatch.deep;
  Color get soft => swatch.soft;
}
