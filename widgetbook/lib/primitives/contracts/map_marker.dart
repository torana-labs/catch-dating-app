import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMapMarker,
  path: '[Core primitives]/Data display',
)
Widget catchMapMarkerContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchMapMarker',
    contractId: 'catch.map_marker',
    states: const [
      'dot',
      'resting',
      'selected',
      'long-label',
      'tappable',
      'night',
      'wide-label',
      'label-before',
    ],
    children: [
      const WidgetbookContractStateCard(
        label: 'dot',
        description: 'A place with no name: the dot in its format colour.',
        child: CatchMapMarker(format: CatchFormat.run),
      ),
      const WidgetbookContractStateCard(
        label: 'resting',
        description: 'The label sits to the right of the dot, on the ground.',
        child: CatchMapMarker(
          format: CatchFormat.courts,
          label: 'Pickleball · Sat',
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'selected',
        description: 'The dot grows and the label takes the format colour.',
        child: CatchMapMarker(
          format: CatchFormat.games,
          selected: true,
          label: 'Trivia · Tue',
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'long-label',
        description: 'A long label ends in an ellipsis.',
        child: CatchMapMarker(
          format: CatchFormat.dinner,
          label: 'The amphitheatre steps beside the harbour',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'tappable',
        description:
            'With onTap the dot and the label take the tap; the marker draws '
            'no press state of its own.',
        child: CatchMapMarker(
          format: CatchFormat.nightsOut,
          label: 'Bar crawl · Fri',
          onTap: () {},
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'night',
        description: 'The ring and a resting label follow the night ground.',
        child: CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchSurface(
            block: CatchSurfaceBlock.tile,
            padding: CatchSurfacePadding.sm,
            child: CatchMapMarker(
              format: CatchFormat.run,
              label: 'Social run · Sun',
            ),
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'wide-label',
        description:
            'A map of one place gives its label a wider limit than the usual '
            'one.',
        child: CatchMapMarker(
          format: CatchFormat.dinner,
          label: 'The amphitheatre steps beside the harbour',
          maxLabelWidth: CatchMapMarker.labelMaxWidth * 2,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'label-before',
        description: 'Near a map’s right edge the label goes to the left.',
        child: CatchMapMarker(
          format: CatchFormat.nightsOut,
          label: 'Copperleaf',
          labelBefore: true,
        ),
      ),
    ],
  );
}
