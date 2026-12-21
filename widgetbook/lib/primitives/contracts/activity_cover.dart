import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const double _coverWidth = 280;
const double _coverHeight = 180;
const double _thumbnailExtent = 96;
const double _thumbnailGlyph = 56;

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchActivityCover,
  path: '[Core primitives]/Media',
)
Widget catchActivityCoverContractStates(BuildContext context) {
  // An activity's real colors, pattern and glyph, as EventBackdropImage
  // passes them.
  Widget cover(
    ActivityKind kind, {
    bool dense = false,
    Alignment iconAlignment = Alignment.bottomRight,
    double iconSize = 132,
  }) {
    final visual = eventActivityVisual(kind, context: context);
    return CatchActivityCover(
      accent: visual.accent,
      deep: visual.deep,
      variant: visual.pattern,
      icon: visual.icon,
      dense: dense,
      iconAlignment: iconAlignment,
      iconSize: iconSize,
    );
  }

  return WidgetbookContractFrame(
    title: 'CatchActivityCover',
    contractId: 'catch.pattern_cover.activity_cover',
    states: const ['full-artwork', 'dense', 'activity-pigment'],
    children: [
      WidgetbookContractStateCard(
        label: 'full-artwork',
        child: SizedBox(
          width: _coverWidth,
          height: _coverHeight,
          child: cover(ActivityKind.socialRun),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'dense',
        child: SizedBox.square(
          dimension: _thumbnailExtent,
          child: cover(
            ActivityKind.pickleball,
            dense: true,
            iconSize: _thumbnailGlyph,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'activity-pigment',
        child: SizedBox(
          width: _coverWidth,
          height: _coverHeight,
          child: cover(ActivityKind.dinner, iconAlignment: Alignment.topRight),
        ),
      ),
    ],
  );
}
