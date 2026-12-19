import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Activity-pigment map pin with an optional selected data flag: a
/// [CatchMapMarker] in the activity's accent.
class ActivityMapPin extends StatelessWidget {
  const ActivityMapPin({
    super.key,
    required this.activityKind,
    this.selected = false,
    this.label,
    this.size,
    this.onTap,
  });

  final ActivityKind activityKind;
  final bool selected;
  final String? label;
  final double? size;

  /// Called when the pin is tapped; null leaves it inert.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CatchMapMarker(
    accent: ActivityPalette.resolve(context, activityKind).accent,
    selected: selected,
    label: label,
    size: size,
    onTap: onTap,
  );
}
