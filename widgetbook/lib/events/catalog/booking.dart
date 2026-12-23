import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_detail_dock.dart';
import 'package:catch_pages/event/event_manage_booking_sheet.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_booking_dock.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'event_scope.dart';
import 'fixtures.dart';

@widgetbook.UseCase(
  name: 'BookingDock states',
  type: EventBookingDock,
  path: '[Event Detail]/Sections',
)
Widget eventDetailBookingDockStates(BuildContext context) {
  const price = EventPagePrice(
    label: '₹1,400',
    unit: 'per person',
    places: '8 places left',
  );
  const scarce = EventPagePrice(
    label: '₹1,400',
    unit: 'per person',
    places: '2 places left',
    scarce: true,
  );
  const states = <(String, EventBookingDock)>[
    (
      'guest',
      EventBookingDock(
        label: 'Sign in to book',
        price: price,
        onPressed: widgetbookNoop,
      ),
    ),
    (
      'bookable, few places left',
      EventBookingDock(
        label: 'Book event',
        price: scarce,
        onPressed: widgetbookNoop,
      ),
    ),
    (
      'pending',
      EventBookingDock(
        label: 'Join event',
        price: price,
        onPressed: null,
        isLoading: true,
      ),
    ),
    (
      'failed',
      EventBookingDock(
        label: 'Join event',
        price: price,
        onPressed: widgetbookNoop,
        errorMessage: 'Unable to book this event right now.',
      ),
    ),
    (
      'full',
      EventBookingDock(
        label: 'Join waitlist',
        price: EventPagePrice(label: '₹1,400', places: 'Full'),
        onPressed: widgetbookNoop,
      ),
    ),
    (
      'offered a place',
      EventBookingDock(
        label: 'Accept your place',
        onPressed: widgetbookNoop,
        secondary: CatchDockAction(label: 'Decline', onPressed: widgetbookNoop),
      ),
    ),
    (
      'not sold in the app',
      EventBookingDock(
        label: 'Paid booking unavailable',
        price: price,
        onPressed: null,
        note:
            'The organizer hasn’t opened paid booking in the app for this event.',
      ),
    ),
  ];
  return WidgetbookScrollCatalogFrame(
    title: 'EventBookingDock',
    catalogId: 'section.event.booking_dock',
    children: [
      for (final (label, dock) in states)
        WidgetbookPageStateCard(
          label: label,
          child: WidgetbookContentFrame(child: dock),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Connected dock states',
  type: EventDetailDock,
  path: '[Event Detail]/Sections',
)
Widget eventDetailDockStates(BuildContext context) {
  final viewerUid = widgetbookEventsViewer.uid;
  final overrides = [
    uidProvider.overrideWithValue(AsyncData<String?>(viewerUid)),
    eventViewerStateProvider(widgetbookEvent.id, viewerUid).overrideWithValue(
      AsyncData(
        widgetbookEventViewerSnapshot(
          widgetbookEvent,
          admission: EventViewerAdmission.none,
        ),
      ),
    ),
    paymentRepositoryProvider.overrideWithValue(
      WidgetbookEventFakePaymentRepository(),
    ),
  ];
  return WidgetbookPageCatalogFrame(
    title: 'EventDetailDock',
    contractId: 'section.event.booking_dock_connected',
    children: [
      WidgetbookPageStateCard(
        label: 'eligible',
        child: WidgetbookFixtureScope(
          overrides: overrides,
          child: EventDetailDock(
            event: widgetbookEvent,
            userProfile: widgetbookEventsViewer,
            organizerId: widgetbookEventsOrganizerId,
            participation: null,
            now: widgetbookEventsNow,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Price leading',
  type: EventPriceText,
  path: '[Event Detail]/Booking Dock',
)
Widget priceLeadingState(BuildContext context) => const EventPriceText(
  price: EventPagePrice(label: '₹1,400', places: '2 places left', scarce: true),
);

@widgetbook.UseCase(
  name: 'Manage a booking',
  type: EventManageBookingSheet,
  path: '[Event Detail]/Sections',
)
Widget eventManageBookingSheetState(BuildContext context) {
  final viewerUid = widgetbookEventsViewer.uid;
  return WidgetbookFixtureScope(
    overrides: [
      uidProvider.overrideWithValue(AsyncData<String?>(viewerUid)),
      eventViewerStateProvider(widgetbookEvent.id, viewerUid).overrideWithValue(
        AsyncData(
          widgetbookEventViewerSnapshot(
            widgetbookEvent,
            admission: EventViewerAdmission.nativeParticipation,
          ),
        ),
      ),
      paymentRepositoryProvider.overrideWithValue(
        WidgetbookEventFakePaymentRepository(),
      ),
    ],
    child: Align(
      alignment: Alignment.bottomCenter,
      child: EventManageBookingSheet(
        title: context.l10n.eventPageManageTitle,
        booking: EventDetailDock(
          event: widgetbookEvent,
          userProfile: widgetbookEventsViewer,
          organizerId: widgetbookEventsOrganizerId,
          participation: widgetbookEventsSignedUp,
          now: widgetbookEventsNow,
        ),
      ),
    ),
  );
}
