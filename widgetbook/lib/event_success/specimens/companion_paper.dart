import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'preview.dart';

@widgetbook.UseCase(
  name: 'CompanionPaperNavigationRow',
  type: CompanionPaperNavigationRow,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Companion folded states',
)
Widget eventSuccessStrictCompanionPaperNavigationRow(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.companion,
    componentName: 'CompanionPaperNavigationRow',
  );
}

@widgetbook.UseCase(
  name: 'CompanionPaperTicket',
  type: CompanionPaperTicket,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Companion folded states',
)
Widget eventSuccessStrictCompanionPaperTicket(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.companion,
    componentName: 'CompanionPaperTicket',
  );
}

@widgetbook.UseCase(
  name: 'CompanionExpectationSection',
  type: CompanionExpectationSection,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Companion folded states',
)
Widget eventSuccessStrictCompanionExpectationSection(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.companion,
    componentName: 'CompanionExpectationSection',
  );
}

@widgetbook.UseCase(
  name: 'CompanionPrivacySection',
  type: CompanionPrivacySection,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Companion folded states',
)
Widget eventSuccessStrictCompanionPrivacySection(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.companion,
    componentName: 'CompanionPrivacySection',
  );
}

@widgetbook.UseCase(
  name: 'CompanionPaperProgressIndicator',
  type: CompanionPaperProgressIndicator,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Companion folded states',
)
Widget eventSuccessStrictCompanionPaperProgressIndicator(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.companion,
    componentName: 'CompanionPaperProgressIndicator',
  );
}

@widgetbook.UseCase(
  name: 'CompanionSelfCheckInSection',
  type: CompanionSelfCheckInSection,
  path:
      '[P1 product surfaces]/Event Success strict coverage/Companion folded states',
)
Widget eventSuccessStrictCompanionSelfCheckInSection(BuildContext context) {
  return eventSuccessStrictPreview(
    context,
    surface: EventSuccessStrictSurface.companion,
    componentName: 'CompanionSelfCheckInSection',
  );
}
