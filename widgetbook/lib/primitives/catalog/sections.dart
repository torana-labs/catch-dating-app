import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';

import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchTimelineStepScope,
  path: '[Core catalog]/Sections',
)
Widget catchTimelineStepScopeCatalogStates(BuildContext context) {
  CatchIndexRow step(String time, String title, CatchMarker marker) =>
      CatchIndexRow(
        title: title,
        subtitle: 'Durbar hall',
        time: time,
        leading: marker,
        density: CatchIndexRowSize.compact,
        onTap: null,
        end: const CatchRowEnd.none(),
      );
  return WidgetbookCatalogFrame(
    title: 'CatchTimelineStepScope',
    catalogId: 'catch.index_row.timeline_step',
    children: [
      WidgetbookCatalogStateCard(
        label: 'joins-next, last-step: a timeline section marks every row',
        child: CatchListSection(
          timeline: true,
          dividers: CatchSectionPlacement.none,
          children: [
            step(
              '7:30',
              'Doors',
              const CatchMarker(tone: CatchMarkerTone.muted),
            ),
            step(
              '8:00',
              'Round one',
              const CatchMarker(tone: CatchMarkerTone.format, live: true),
            ),
            step(
              '9:15',
              'Reveal',
              const CatchMarker(variant: CatchMarkerVariant.ring),
            ),
          ],
        ),
      ),
      WidgetbookCatalogStateCard(
        label: 'outside-timeline: the marker centres in the row',
        child: step(
          '7:30',
          'Doors',
          const CatchMarker(tone: CatchMarkerTone.muted),
        ),
      ),
    ],
  );
}
