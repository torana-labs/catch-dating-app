import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventActivityBadge extends StatelessWidget {
  const EventActivityBadge({
    super.key,
    required this.visual,
    this.size = CatchLayout.eventActivityStampExtent,
    this.iconSize = CatchLayout.eventActivityStampIconSize,
  });

  final EventActivityVisualSpec visual;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return CatchIconTile(
      icon: visual.icon,
      iconColor: visual.deep,
      // The activity's colour, thin enough to read as a tint on a page and
      // strong enough to show on a grey box.
      backgroundColor: visual.accent.withValues(alpha: CatchOpacity.subtleFill),
      size: size,
      iconSize: iconSize,
      radius: CatchRadius.pill,
    );
  }
}
