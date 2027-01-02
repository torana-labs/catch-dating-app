import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event on a map: a [CatchMapMarker] in the format colour its activity
/// takes, the same one its date tile has.
class ActivityMapPin extends StatelessWidget {
  const ActivityMapPin({
    super.key,
    required this.activityKind,
    this.selected = false,
    this.label,
    this.onTap,
  });

  final ActivityKind activityKind;
  final bool selected;
  final String? label;

  /// Called when the dot or its label is tapped; null leaves the pin inert.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => CatchMapMarker(
    format: catchFormatForActivity(activityKind),
    selected: selected,
    label: label,
    onTap: onTap,
  );
}
