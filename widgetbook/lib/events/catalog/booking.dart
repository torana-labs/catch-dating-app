import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_viewer_state_provider.dart';
import 'package:catch_dating_app/contexts/bookings/domain/event_viewer_state.dart';
import 'package:catch_dating_app/pages/event/event_detail_dock.dart';
import 'package:catch_dating_app/pages/event/widgets/event_booking_dock.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'event_scope.dart';
import 'fixtures.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'BookingDock states',
  type: EventBookingDock,
  path: '[Event Detail]/Sections',
)
Widget eventDetailBookingDockStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookScrollCatalogFrame(
    title: 'EventBookingDock',
    catalogId: 'section.event.booking_dock',
    children: [
      WidgetbookPageStateCard(
        label: 'guest',
        child: const WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Sign in to book this event',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'bookable with price',
        child: WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Book event',
            onPressed: widgetbookNoop,
            leadingContent: const EventPriceText(
              price: '₹1,400',
              note: '2 spots left',
              warn: true,
            ),
            buttonAccentColor: t.primary,
            catchLine: 'After the event, stay in touch with anyone who went',
            catchLineAccent: t.primary,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'pending',
        child: WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Join event - 3 spots left',
            onPressed: null,
            isLoading: true,
            buttonAccentColor: t.primary,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'failed mutation',
        child: WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Join event - 3 spots left',
            onPressed: widgetbookNoop,
            errorMessage: 'Unable to book this event right now.',
            buttonAccentColor: t.primary,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'booked',
        child: WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Cancel booking',
            onPressed: widgetbookNoop,
            leadingContent: EventDockStatusText(
              icon: CatchIcons.success,
              label: "You're in!",
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'waitlist',
        child: const WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Join waitlist',
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'waitlist offer',
        child: WidgetbookContentFrame(
          child: EventBookingDock(
            label: 'Accept spot',
            onPressed: widgetbookNoop,
            leadingContent: WaitlistOfferNotice(
              expiresAt: widgetbookEventsNow.add(const Duration(hours: 5)),
              isDeclining: false,
              onDecline: widgetbookNoop,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'full / cancelled / past / attended',
        child: Column(
          children: [
            const WidgetbookContentFrame(
              child: EventBookingDock(
                label: 'Spots for your gender are full',
                onPressed: null,
              ),
            ),
            gapH12,
            const WidgetbookContentFrame(
              child: EventBookingDock(
                label: 'This event has ended',
                onPressed: null,
              ),
            ),
            gapH12,
            WidgetbookContentFrame(
              child: EventBookingDock(
                label: 'You attended this event',
                onPressed: null,
                leadingContent: EventDockStatusText(
                  icon: CatchIcons.activity,
                  label: 'Completed',
                ),
              ),
            ),
          ],
        ),
      ),
      WidgetbookPageStateCard(
        label: 'host hidden',
        child: const WidgetbookEventHiddenSectionState(
          message: 'No booking dock is composed in host app context.',
        ),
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
Widget priceLeadingState(BuildContext context) {
  return const EventPriceText(
    price: '₹1,400',
    note: '2 spots left',
    warn: true,
  );
}

@widgetbook.UseCase(
  name: 'Waitlist offer leading',
  type: WaitlistOfferNotice,
  path: '[Event Detail]/Booking Dock',
)
Widget waitlistOfferLeadingState(BuildContext context) {
  return WaitlistOfferNotice(
    expiresAt: widgetbookEventsNow.add(const Duration(hours: 5)),
    isDeclining: false,
    onDecline: widgetbookNoop,
  );
}

@widgetbook.UseCase(
  name: 'Status leading states',
  type: EventDockStatusText,
  path: '[Event Detail]/Booking Dock',
)
Widget eventCtaStatusLeadingStates(BuildContext context) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      EventDockStatusText(icon: CatchIcons.success, label: "You're in!"),
      gapH12,
      EventDockStatusText(icon: CatchIcons.activity, label: 'Completed'),
    ],
  );
}
