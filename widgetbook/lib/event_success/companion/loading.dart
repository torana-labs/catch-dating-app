import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/page_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Route states',
  type: CompanionRouteStatePage,
  path: '[P1 product surfaces]/Event Success companion',
)
Widget companionRouteStatePageStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'CompanionRouteStatePage',
    contractId: 'state.event_success.companion.route',
    children: [
      for (final (label, state) in [
        ('loading', EventSuccessCompanionRouteState.loading()),
        (
          'event load error',
          EventSuccessCompanionRouteState.error(
            error: Exception('offline'),
            retryIntent: EventSuccessCompanionRetryIntent.event,
          ),
        ),
        (
          'no booking',
          EventSuccessCompanionRouteState.message(
            reason: EventSuccessCompanionRouteReason.noBooking,
            title: 'No booking for this event',
            message: 'Book a spot to open the live guide.',
          ),
        ),
      ])
        WidgetbookPageStateCard(
          label: label,
          child: WidgetbookCompanionDeviceFrame(
            child: CompanionRouteStatePage(
              state: state,
              onRetry: widgetbookNoop,
            ),
          ),
        ),
    ],
  );
}
