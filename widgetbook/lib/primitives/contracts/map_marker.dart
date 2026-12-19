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
  final accent = CatchTokens.of(context).primary;
  return WidgetbookContractFrame(
    title: 'CatchMapMarker',
    contractId: 'catch.map_marker',
    states: const [
      'resting',
      'selected',
      'selected-label',
      'custom-size',
      'tappable',
      'night',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'resting',
        description: 'A place on the map at the resting size.',
        child: CatchMapMarker(accent: accent),
      ),
      WidgetbookContractStateCard(
        label: 'selected',
        description: 'The chosen place grows to the selected size.',
        child: CatchMapMarker(accent: accent, selected: true),
      ),
      WidgetbookContractStateCard(
        label: 'selected-label',
        description: 'A chosen place with a label raises a flag in capitals.',
        child: CatchMapMarker(accent: accent, selected: true, label: 'Dinner'),
      ),
      WidgetbookContractStateCard(
        label: 'custom-size',
        description: 'A caller can set the glyph size for either state.',
        child: CatchMapMarker(accent: accent, size: 44),
      ),
      WidgetbookContractStateCard(
        label: 'tappable',
        description:
            'With onTap the flag and the glyph take the tap; the marker draws '
            'no press state of its own.',
        child: CatchMapMarker(
          accent: accent,
          selected: true,
          label: 'Pub quiz',
          onTap: () {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'The shadow and the flag follow the night theme.',
        child: CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchSurface(
            block: CatchSurfaceBlock.plain,
            padding: CatchSurfacePadding.sm,
            // Read the glyph color inside the night root, as a caller on a
            // night map would, so it contrasts with the night ground.
            child: Builder(
              builder: (context) => CatchMapMarker(
                accent: CatchTokens.of(context).primary,
                selected: true,
                label: 'Social run',
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
