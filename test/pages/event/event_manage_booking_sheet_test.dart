import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_detail_dock.dart';
import 'package:catch_pages/event/event_manage_booking_sheet.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();

void main() {
  final start = DateTime(2030, 6, 6, 7);
  final now = start.subtract(const Duration(days: 2));

  Future<void> open(
    WidgetTester tester, {
    required Event event,
    required EventViewerState viewer,
    required EventParticipationStatus? status,
    FakeEventRepository? events,
    List<Override> overrides = const [],
  }) async {
    final booking = EventDetailDock(
      event: event,
      organizerId: event.organizerId,
      userProfile: buildUser(),
      now: now,
      participation: status == null
          ? null
          : buildEventParticipation(
              event: event,
              uid: 'runner-1',
              status: status,
            ),
    );
    await pumpEventsTestApp(
      tester,
      Builder(
        builder: (context) => CatchButton(
          label: 'Open',
          onPressed: () => showEventManageBookingSheet(
            context,
            title: _l10n.eventPageManageTitle,
            booking: booking,
          ),
        ),
      ),
      overrides: [
        eventViewerStateProvider(
          event.id,
          'runner-1',
        ).overrideWithValue(AsyncData(viewer)),
        watchCrossPathsEventConsentProvider(
          event.id,
          'runner-1',
        ).overrideWith((ref) => Stream.value(null)),
        eventRepositoryProvider.overrideWith(
          (ref) => events ?? FakeEventRepository(),
        ),
        paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
        ...overrides,
      ],
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
  }

  Finder label(String text) => find.widgetWithText(CatchButton, text);

  testWidgets('a paid booking says the refund rule, cancels and closes', (
    tester,
  ) async {
    final events = FakeEventRepository();
    final event = buildEvent(startTime: start, priceInPaise: 49900);
    await open(
      tester,
      event: event,
      viewer: viewerFixture(admission: 'nativeParticipation'),
      status: EventParticipationStatus.signedUp,
      events: events,
    );

    expect(
      find.text(event.effectiveEventPolicy.cancellationPolicy.attendeeSummary),
      findsOneWidget,
    );
    expect(find.text(_l10n.eventMessagesTitle), findsOneWidget);
    await tester.tap(label('Cancel booking'));
    await pumpFeatureUi(tester);

    expect(events.cancelledEventId, event.id);
    expect(find.byType(EventManageBookingSheet), findsNothing);
  });

  testWidgets('a waiting guest leaves the waitlist without a refund rule', (
    tester,
  ) async {
    final events = FakeEventRepository();
    final event = buildEvent(startTime: start, priceInPaise: 49900);
    await open(
      tester,
      event: event,
      viewer: viewerFixture(reason: 'full', waitlisted: true),
      status: EventParticipationStatus.waitlisted,
      events: events,
    );

    expect(
      find.text(event.effectiveEventPolicy.cancellationPolicy.attendeeSummary),
      findsNothing,
    );
    await tester.tap(label('Leave waitlist'));
    await pumpFeatureUi(tester);

    expect(events.leftWaitlistEventId, event.id);
    expect(find.byType(EventManageBookingSheet), findsNothing);
  });

  testWidgets('after the event only the choices are left', (tester) async {
    final event = buildEvent(
      startTime: now.subtract(const Duration(days: 1)),
      endTime: now.subtract(const Duration(hours: 22)),
    );
    await open(
      tester,
      event: event,
      viewer: viewerFixture(
        reason: 'past',
        admission: 'nativeParticipation',
        attendance: 'attended',
      ),
      status: EventParticipationStatus.attended,
    );

    expect(find.text(_l10n.eventMessagesTitle), findsOneWidget);
    expect(find.byType(CatchButton), findsOneWidget);
  });
}
