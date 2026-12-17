import 'package:catch_dating_app/pages/event/event_book_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'Book sheet states',
  type: EventBookSheet,
  path: '[Event Detail]/Booking Dock',
)
Widget eventBookSheetStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'EventBookSheet',
    contractId: 'section.event.book_sheet',
    children: [
      WidgetbookPageStateCard(
        label: 'free place',
        child: WidgetbookFixtureScope(
          overrides: const [],
          child: EventBookSheet(
            event: widgetbookEvent,
            placesNote: '3 spots left',
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'paid place with number',
        child: WidgetbookFixtureScope(
          overrides: const [],
          child: EventBookSheet(
            event: widgetbookEvent,
            price: '₹1,400',
            placesNote: '3 spots left',
            phoneNumber: '+91 98765 43210',
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'run questions first',
        child: WidgetbookFixtureScope(
          overrides: const [],
          child: EventBookSheet(
            event: widgetbookEvent,
            runQuestionsFor: widgetbookEventsViewer,
          ),
        ),
      ),
    ],
  );
}
