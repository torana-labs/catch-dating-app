import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';

import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchTicketDivider,
  path: '[Core catalog]/Event cards',
)
Widget eventTicketSurfaceCatalogStates(BuildContext context) {
  return WidgetbookCatalogFrame(
    title: 'Event ticket surface atoms',
    catalogId: 'events.widgets.event_ticket_surface',
    children: [
      WidgetbookCatalogStateCard(
        label: 'perforated divider',
        child: Column(children: [const CatchTicketDivider()]),
      ),
    ],
  );
}
