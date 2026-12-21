import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Activity-pigment backdrop art for event media: the activity's
/// [CatchActivityCover] in its colors, pattern and glyph.
class EventBackdropImage extends StatelessWidget {
  const EventBackdropImage({
    super.key,
    required this.visual,
    this.dense = false,
    this.iconAlignment = Alignment.bottomRight,
    this.iconSize = 132,
    this.iconOpacity = CatchOpacity.activityArtworkGlyph,
    this.patternOpacity = CatchOpacity.activityArtworkPattern,
  });

  final EventActivityVisualSpec visual;
  final bool dense;
  final Alignment iconAlignment;
  final double iconSize;
  final double iconOpacity;
  final double patternOpacity;

  @override
  Widget build(BuildContext context) => CatchActivityCover(
    accent: visual.accent,
    deep: visual.deep,
    variant: visual.pattern,
    icon: visual.icon,
    dense: dense,
    iconAlignment: iconAlignment,
    iconSize: iconSize,
    iconOpacity: iconOpacity,
    patternOpacity: patternOpacity,
  );
}
