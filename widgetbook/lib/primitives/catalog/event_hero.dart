import 'package:catch_dating_app/contexts/events/parts/event_activity_visuals.dart';
import 'package:catch_dating_app/contexts/events/parts/event_backdrop_image.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/catalog_preview.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Catalog states',
  type: CatchTicketDivider,
  path: '[Core catalog]/Event cards',
)
Widget eventTicketSurfaceCatalogStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookCatalogFrame(
    title: 'Event ticket surface atoms',
    catalogId: 'events.widgets.event_ticket_surface',
    children: [
      WidgetbookCatalogStateCard(
        label: 'perforated divider / clipped shape',
        child: Column(
          children: [
            const CatchTicketDivider(),
            gapH16,
            PhysicalShape(
              clipper: const CatchTicketShapeClipper(
                cornerRadius: CatchRadius.lg,
                notchRadius: CatchLayout.ticketNotchRadius,
                notchDepth: CatchLayout.ticketNotchDepth,
                notchCenterY: 86,
              ),
              color: t.surface,
              elevation: CatchElevation.physicalTicket,
              child: SizedBox(
                height: WidgetbookPreviewLayout.catalogFeaturePanelHeight,
                child: Column(
                  children: [
                    Expanded(
                      child: EventBackdropImage(
                        visual: eventActivityVisual(
                          ActivityKind.socialRun,
                          context: context,
                        ),
                        dense: true,
                      ),
                    ),
                    const CatchTicketDivider(),
                    const Padding(
                      padding: EdgeInsets.all(CatchSpacing.s4),
                      child: Text('Ticket body surface'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
