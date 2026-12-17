import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/parts/event_activity_visuals.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/pages/event/tiles/event_date_rail_card.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/contract_preview.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'Date rail card',
  type: EventDateRailCard,
  path: '[Events]/Tiles',
)
Widget eventDateRailCardState(BuildContext context) {
  return EventDateRailCard(
    event: widgetbookEvent,
    kicker: widgetbookEventsOrganizer.name,
    title: widgetbookEvent.eventFormat.label,
    supportingLabel: '5 km · Conversational · Carter Road Jetty',
    capacityLabel: '18 going · 6 left',
    onTap: widgetbookNoop,
  );
}

@widgetbook.UseCase(
  name: 'Ticket stub states',
  type: EventTicketStubRow,
  path: '[Events]/Tiles',
)
Widget eventTicketStubStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      EventTicketStubRow(
        decisionLabel: '6:30 PM · 18 going · 6 left',
        priceLabel: 'Free',
        statusColor: t.accent,
      ),
      gapH16,
      EventTicketStubRow(
        decisionLabel: '7:00 PM · Waitlist open',
        statusLabel: 'Request',
        priceLabel: 'From ₹499',
        statusColor: t.warning,
      ),
    ],
  );
}

@widgetbook.UseCase(name: 'Date rail', type: DateRail, path: '[Events]/Tiles')
Widget eventDateRailState(BuildContext context) {
  return DateRail(
    startTime: widgetbookEvent.startTime,
    format: catchFormatForActivity(widgetbookEvent.activityKind),
    activityIcon: eventActivityVisual(
      widgetbookEvent.activityKind,
      context: context,
    ).icon,
  );
}

@widgetbook.UseCase(
  name: 'Perforation line',
  type: PerforationDivider,
  path: '[Events]/Tiles',
)
Widget eventPerforationLineState(BuildContext context) {
  return SizedBox(
    height: WidgetbookPreviewLayout.profileCompactPreviewHeight,
    child: PerforationDivider(
      color: CatchTokens.of(context).ticketPerforationLine,
    ),
  );
}
