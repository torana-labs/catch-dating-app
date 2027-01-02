import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_bookings/data/event_viewer_state_provider.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/data/event_calendar_links.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

/// What the page says and offers a guest whose booking stands somewhere: it
/// never tells them the wrong thing, and never leaves them without a way on.
void main() {
  final start = DateTime(2030, 6, 6, 7);
  final now = start.subtract(const Duration(days: 2));
  var calendarOpens = true;

  Future<void> open(
    WidgetTester tester, {
    required Event event,
    required AsyncValue<EventViewerState> viewer,
    EventParticipation? participation,
    EventPage? page,
    bool hasPage = true,
    bool isSaved = false,
    EventSuccessPlan? plan,
  }) async {
    await pumpEventsTestApp(
      tester,
      EventDetailScreen(
        enableMapNetworkTiles: false,
        organizerId: event.organizerId,
        eventId: event.id,
      ),
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => now)),
        fetchOrganizerProvider(
          event.organizerId,
        ).overrideWith((ref) async => buildOrganizer()),
        eventViewerStateProvider(
          event.id,
          'runner-1',
        ).overrideWithValue(viewer),
        watchCrossPathsEventConsentProvider(
          event.id,
          'runner-1',
        ).overrideWith((ref) => Stream.value(null)),
        eventChatAccessProvider(event.id).overrideWithValue(
          const AsyncError(PermissionException('denied'), StackTrace.empty),
        ),
        eventDetailViewModelProvider(event.id).overrideWith(
          (ref) => AsyncData(
            EventDetailViewModel(
              page: hasPage ? page ?? buildEventPage(event) : null,
              event: event,
              userProfile: buildUser(),
              reviews: const [],
              isAuthenticated: true,
              isHost: false,
              isSaved: isSaved,
              participation: participation,
            ),
          ),
        ),
        watchEventSuccessPlanProvider(
          event.id,
        ).overrideWith((ref) => Stream.value(plan)),
        paymentRepositoryProvider.overrideWithValue(FakePaymentRepository()),
        nativeCalendarLauncherProvider.overrideWithValue(
          (_) async => calendarOpens,
        ),
      ],
    );
    await pumpFeatureUi(tester);
  }

  EventParticipation standing(
    Event event,
    EventParticipationStatus status, {
    EventWaitlistOfferStatus? offer,
  }) => buildEventParticipation(
    event: event,
    uid: 'runner-1',
    status: status,
    waitlistOfferStatus: offer,
    waitlistOfferExpiresAt: offer == null
        ? null
        : now.add(const Duration(hours: 1)),
  );

  Finder button(String label) => find.widgetWithText(CatchButton, label);

  for (final status in [
    EventParticipationStatus.signedUp,
    EventParticipationStatus.waitlisted,
  ]) {
    testWidgets('a ${status.name} guest whose booking cannot be read may try '
        'again', (tester) async {
      final event = buildEvent(startTime: start);
      await open(
        tester,
        event: event,
        viewer: const AsyncError(
          NetworkException('unavailable', 'offline'),
          StackTrace.empty,
        ),
        participation: standing(event, status),
      );

      expect(button(_l10n.eventsEventViewerRetryBooking), findsOneWidget);
      expect(find.byType(CatchNotice), findsOneWidget);
    });
  }

  testWidgets('an approved guest is told so when they cannot book yet', (
    tester,
  ) async {
    final event = buildEvent(
      startTime: start,
      eventPolicy: EventPolicyBundle.requestToJoinEvent(
        capacityLimit: 12,
        basePriceInPaise: 0,
      ),
    );
    await open(
      tester,
      event: event,
      viewer: AsyncData(
        viewerFixture(reason: 'scheduleConflict', review: 'approved'),
      ),
      participation: standing(event, EventParticipationStatus.waitlisted),
    );

    expect(find.text(_l10n.eventPageApprovedTitle), findsOneWidget);
    expect(find.text(_l10n.eventPageRequestedTitle), findsNothing);
    expect(button(_l10n.eventsEventViewerBookingUnavailable), findsOneWidget);
  });

  testWidgets('a clash names the other event and when it is', (tester) async {
    final event = buildEvent(startTime: start);
    await open(
      tester,
      event: event,
      viewer: AsyncData(
        viewerFixture(
          reason: 'scheduleConflict',
          conflict: guestEventCardOf(buildEvent(id: 'other', startTime: start)),
        ),
      ),
    );
    expect(find.textContaining('You’re going to'), findsOneWidget);
    expect(button(_l10n.eventsEventViewerBookingUnavailable), findsOneWidget);
  });

  testWidgets('the guide is offered only where the host made one', (
    tester,
  ) async {
    final event = buildEvent(startTime: start);
    for (final plan in [
      EventSuccessPlan.defaultForEvent(event, now: now),
      null,
    ]) {
      await open(
        tester,
        event: event,
        viewer: AsyncData(viewerFixture(admission: 'nativeParticipation')),
        participation: standing(event, EventParticipationStatus.signedUp),
        plan: plan,
      );
      expect(
        find.text('Event guide', skipOffstage: false),
        plan == null ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('only a guest who came can stay in touch afterwards', (
    tester,
  ) async {
    final event = buildEvent(
      startTime: now.subtract(const Duration(hours: 5)),
      endTime: now.subtract(const Duration(hours: 3)),
    );
    for (final status in [
      EventParticipationStatus.attended,
      EventParticipationStatus.signedUp,
    ]) {
      await open(
        tester,
        event: event,
        viewer: AsyncData(viewerFixture(reason: 'past')),
        participation: standing(event, status),
        plan: EventSuccessPlan.defaultForEvent(event, now: now),
      );
      expect(
        find.text('See who you met and stay in touch.', skipOffstage: false),
        status == EventParticipationStatus.attended
            ? findsOneWidget
            : findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a booking that failed shows on its own event only', (
    tester,
  ) async {
    final event = buildEvent(startTime: start);
    for (final failed in ['another-event', event.id]) {
      await open(
        tester,
        event: event,
        viewer: AsyncData(viewerFixture(route: 'catchFreeBooking')),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(EventDetailScreen)),
      );
      await EventBookingController.bookMutation(failed)
          .run(container, (_) async => throw StateError('refused'))
          .then((_) {}, onError: (Object _) {});
      await pumpFeatureUi(tester);
      expect(
        find.text('Something went wrong. Try again.'),
        failed == event.id ? findsWidgets : findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final saved in [false, true]) {
    testWidgets('an event that is over ${saved ? 'can leave' : 'cannot join'} '
        'the saved ones', (tester) async {
      await open(
        tester,
        event: buildEvent(startTime: now.subtract(const Duration(days: 1))),
        viewer: AsyncData(viewerFixture()),
        isSaved: saved,
      );

      expect(
        find.byKey(const ValueKey('event-detail-save')),
        saved ? findsOneWidget : findsNothing,
      );
    });
  }

  for (final saved in [false, true]) {
    testWidgets('${saved ? 'a saved' : 'an unsaved'} event shows its own '
        'bookmark', (tester) async {
      await open(
        tester,
        event: buildEvent(startTime: start),
        viewer: AsyncData(viewerFixture()),
        isSaved: saved,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('event-detail-save')),
          matching: find.byIcon(
            saved ? CatchIcons.bookmarkSaved : CatchIcons.bookmark,
          ),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('an offered guest sees what the place costs them', (
    tester,
  ) async {
    final event = buildEvent(startTime: start, priceInPaise: 49900);
    await open(
      tester,
      event: event,
      viewer: AsyncData(
        viewerFixture(route: 'catchWaitlistOffer', price: 39900),
      ),
      participation: standing(
        event,
        EventParticipationStatus.waitlisted,
        offer: EventWaitlistOfferStatus.active,
      ),
    );

    expect(find.text(_l10n.eventPageOfferTitle), findsOneWidget);
    expect(find.textContaining('399'), findsOneWidget);
    expect(find.textContaining('499'), findsNothing);
  });

  testWidgets('a booked guest finds an event that has no page yet', (
    tester,
  ) async {
    final event = buildEvent(name: 'Sunrise 5K', startTime: start);
    await open(
      tester,
      event: event,
      viewer: AsyncData(viewerFixture(admission: 'nativeParticipation')),
      participation: standing(event, EventParticipationStatus.signedUp),
      hasPage: false,
    );

    expect(find.text('Sunrise 5K'), findsWidgets);
    expect(find.text(_l10n.eventPageBookedTitle), findsOneWidget);
    expect(
      find.text(_l10n.eventPageManageTitle, skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('a calendar that does not open says so at the bottom, until the '
      'next try', (tester) async {
    final event = buildEvent(name: 'Sunrise 5K', startTime: start);
    calendarOpens = false;
    await open(
      tester,
      event: event,
      viewer: AsyncData(viewerFixture(admission: 'nativeParticipation')),
      participation: standing(event, EventParticipationStatus.signedUp),
    );
    final notice = find.descendant(
      of: find.byType(CatchDock),
      matching: find.byType(CatchNotice),
    );
    await tester.tap(button(_l10n.eventPageAddToCalendar));
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));
    expect(notice, findsOneWidget);

    calendarOpens = true;
    await tester.tap(button(_l10n.eventPageAddToCalendar));
    await pumpFeatureUi(tester);
    expect(notice, findsNothing);
  });

  // Every state on a narrow phone and at large text, with long names. The
  // window is tall enough to lay the whole page out, and any overflow fails.
  for (final (label, width, scale) in [
    ('320 wide', 320.0, 1.0),
    ('320 wide with larger text', 320.0, 1.3),
    ('390 wide with text doubled', 390.0, 2.0),
  ]) {
    for (final (name, status, viewer, offer) in [
      ('to book', null, viewerFixture(price: 49900), null),
      ('full', null, viewerFixture(reason: 'full'), null),
      (
        'booked',
        EventParticipationStatus.signedUp,
        viewerFixture(admission: 'nativeParticipation'),
        null,
      ),
      (
        'waiting',
        EventParticipationStatus.waitlisted,
        viewerFixture(reason: 'full', waitlisted: true),
        null,
      ),
      (
        'offered',
        EventParticipationStatus.waitlisted,
        viewerFixture(route: 'catchWaitlistOffer', price: 39900),
        EventWaitlistOfferStatus.active,
      ),
    ]) {
      testWidgets('an event $name fits $label', (tester) async {
        tester.view.physicalSize = Size(width, 6000);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final event = buildEvent(
          name: 'Thursday Evening Long Table Supper and Storytelling',
          startTime: start,
          priceInPaise: 49900,
          meetingPoint: 'Carter Road Amphitheatre, north entrance steps',
          locationDetails: 'Meet by the sea-facing steps, past the kiosk',
          itinerary: const [
            EventItineraryItem(
              id: 'step-1',
              kind: EventItineraryKind.gather,
              offsetMinutes: 0,
              title: 'Meet, stretch and warm up together',
              description: 'Bags go in the van. Say hello to your host.',
              routeDistanceMeters: 6000,
            ),
          ],
        );
        await open(
          tester,
          event: event,
          viewer: AsyncData(viewer),
          participation: status == null
              ? null
              : standing(event, status, offer: offer),
          page: buildEventPage(
            event,
            organizer: buildOrganizer(
              name: 'Bandra Dawn and Dusk Running Collective',
            ),
            verified: true,
            included: 'Coffee and a banana at the finish.',
            requirements: 'Ages 21 and over. Bring water and running shoes.',
            accessibility: 'Flat, paved route.',
            reviews: [
              buildReview(
                reviewerName: 'Neha Venkataraghavan',
                comment: 'Warm hosting, clear route, and easy conversation.',
              ),
            ],
            moreEvents: [
              buildEvent(
                id: 'event-2',
                name: 'Wednesday Morning Recovery Run and Breakfast',
                startTime: start.add(const Duration(days: 7)),
                priceInPaise: 129900,
              ),
            ],
          ),
        );
        expect(find.text(_l10n.eventPageMoreTitle), findsOneWidget);
      });
    }
  }
}
