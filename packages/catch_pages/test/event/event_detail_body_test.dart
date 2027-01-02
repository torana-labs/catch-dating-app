import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_page_section.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime(2026, 6, 1, 9);
  final start = DateTime(2026, 6, 6, 7);

  EventPageState stateFor({
    bool full = true,
    EventPageStatus? status,
    EventPageYourBooking yourBooking = const EventPageYourBooking(),
  }) {
    final event = buildEvent(
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
      bookedCount: full ? 3 : null,
      priceInPaise: 49900,
      photoUrl: 'https://img.example.test/run.jpg',
    );
    return eventPageStateFrom(
      page: buildEventPage(
        event,
        organizer: buildOrganizer(),
        verified: true,
        reviews: full ? [buildReview()] : const [],
        welcome: full ? const [EventPageWelcome.introductions] : const [],
        moreEvents: full
            ? [
                buildEvent(
                  id: 'event-2',
                  startTime: now.add(const Duration(days: 9)),
                  endTime: now.add(const Duration(days: 9, hours: 2)),
                ),
              ]
            : const [],
      ),
      event: event,
      l10n: l10n,
      now: now,
      status: status,
      yourBooking: yourBooking,
    );
  }

  Future<void> pump(
    WidgetTester tester,
    EventPageState state, {
    VoidCallback? onOpenOrganizer,
    VoidCallback? onMessageHost,
    VoidCallback? onWriteReview,
    VoidCallback? onOpenChat,
    VoidCallback? onRetryChat,
    VoidCallback? onManage,
    bool showsPrice = true,
    double width = 390,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 5000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await pumpEventsTestApp(
      tester,
      CatchRoot(
        child: CatchScreen(
          body: EventDetailBody(
            state: state,
            enableMapNetworkTiles: false,
            showsPrice: showsPrice,
            booking: const Text('Book here'),
            onOpenOrganizer: onOpenOrganizer ?? () {},
            onOpenMap: () {},
            onOpenEvent: (_) {},
            onOpenCompanion: () {},
            onInvite: (_) {},
            onAddToCalendar: (_) {},
            onOpenChat: onOpenChat,
            onRetryChat: onRetryChat,
            onManage: onManage,
            onWriteReview: onWriteReview,
            onMessageHost: onMessageHost,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void inOrder(WidgetTester tester, List<Type> sections) {
    for (var i = 1; i < sections.length; i += 1) {
      expect(
        tester.getTopLeft(find.byType(sections[i - 1])).dy,
        lessThan(tester.getTopLeft(find.byType(sections[i])).dy),
        reason: '${sections[i - 1]} above ${sections[i]}',
      );
    }
  }

  testWidgets('draws the sections in the shared order', (tester) async {
    await pump(tester, stateFor());

    inOrder(tester, [
      EventPageHeader,
      EventFactsSection,
      EventWelcomeSection,
      EventGettingThereSection,
      EventPageReviewsSection,
      EventMoreSection,
    ]);
    expect(find.byType(EventStatusSection), findsNothing);
    expect(find.byType(EventYourBookingSection), findsNothing);
    // How many are going is one of the facts, not a section of its own.
    expect(
      find.descendant(
        of: find.byType(EventFactsSection),
        matching: find.textContaining(' going'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a women-led event says so once, with a photo or without', (
    tester,
  ) async {
    for (final photoUrl in ['https://img.example.test/run.jpg', null]) {
      final event = buildEvent(photoUrl: photoUrl);
      EventPageState stateOf({required bool womenLed}) => eventPageStateFrom(
        page: buildEventPage(event, womenLed: womenLed),
        event: event,
        l10n: l10n,
        now: now,
      );
      await pump(tester, stateOf(womenLed: true));
      expect(find.text('Women-led'), findsOneWidget, reason: '$photoUrl');
      expect(
        tester.getSize(find.widgetWithText(CatchBadge, 'Women-led')).width,
        lessThan(150),
        reason: 'the badge fits its words, $photoUrl',
      );
      await pump(tester, stateOf(womenLed: false));
      expect(find.text('Women-led'), findsNothing);
    }
  });

  testWidgets(
    'a wide window keeps the booking and the facts beside the event',
    (tester) async {
      await pump(tester, stateFor(), width: 1100);
      final welcome = tester.getRect(find.byType(EventWelcomeSection));
      final booking = tester.getRect(find.text('Book here'));
      final facts = tester.getRect(find.byType(EventFactsSection));
      expect(booking.left, greaterThan(welcome.right));
      expect(facts.top, greaterThan(booking.bottom));
      expect(facts.top, lessThan(welcome.bottom));

      // In one column the dock carries the booking, and the order is the
      // website's.
      await pump(tester, stateFor(), width: 800);
      expect(find.text('Book here'), findsNothing);
      inOrder(tester, [EventFactsSection, EventWelcomeSection]);
    },
  );

  testWidgets('says the name, the organizer and the price once', (
    tester,
  ) async {
    final state = stateFor();
    await pump(tester, state);

    for (final text in [state.title, 'Stride Social', state.price.label]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text(l10n.eventPageVerified), findsOneWidget);
    // The booking bar carries the price when there is one.
    await pump(tester, state, showsPrice: false);
    expect(find.text(state.price.label), findsNothing);
  });

  testWidgets('leaves out sections with nothing to show', (tester) async {
    await pump(tester, stateFor(full: false));

    expect(find.byType(EventGettingThereSection), findsOneWidget);
    for (final section in [
      EventWelcomeSection,
      EventPageReviewsSection,
      EventMoreSection,
    ]) {
      expect(find.byType(section), findsNothing, reason: '$section');
    }
    expect(find.textContaining(' going'), findsNothing);
  });

  testWidgets('opens the organizer and messages the host', (tester) async {
    var opened = 0;
    var messaged = 0;
    await pump(
      tester,
      stateFor(),
      onOpenOrganizer: () => opened += 1,
      onMessageHost: () => messaged += 1,
    );

    await tester.tap(find.text('Stride Social'));
    await tester.tap(find.text(l10n.organizerPageMessageHost));
    await tester.pump();

    expect(opened, 1);
    expect(messaged, 1);
  });

  testWidgets('a booked guest manages the booking and opens the chat', (
    tester,
  ) async {
    var managed = 0;
    var chatted = 0;
    var retried = 0;
    final status = EventPageStatus(
      kind: EventPageStatusKind.booked,
      title: l10n.eventPageBookedTitle,
    );
    await pump(
      tester,
      stateFor(
        status: status,
        yourBooking: const EventPageYourBooking(
          chat: EventPageChat.open,
          canLeave: true,
          preferences: true,
        ),
      ),
      onManage: () => managed += 1,
      onOpenChat: () => chatted += 1,
    );

    inOrder(tester, [
      EventStatusSection,
      EventFactsSection,
      EventYourBookingSection,
    ]);
    await tester.tap(find.text(l10n.eventPageManageTitle));
    await tester.tap(find.text(l10n.eventChatTitle));
    expect((managed, chatted), (1, 1));

    await pump(
      tester,
      stateFor(
        status: status,
        yourBooking: const EventPageYourBooking(
          chat: EventPageChat.failed,
          canLeave: true,
        ),
      ),
      onRetryChat: () => retried += 1,
    );
    expect(
      tester.getTopLeft(find.byType(CatchNotice)).dy,
      greaterThan(tester.getTopLeft(find.text(l10n.eventPageManageTitle)).dy),
    );
    await tester.tap(find.text(l10n.eventPageChatRetry));
    expect(retried, 1);
  });

  testWidgets('after the event, a review and what is next come first', (
    tester,
  ) async {
    var wrote = 0;
    await pump(
      tester,
      stateFor(
        status: EventPageStatus(
          kind: EventPageStatusKind.attended,
          title: l10n.eventPageAttendedAsk,
          reviewLabel: l10n.reviewsReviewsSectionLabelWriteAReview,
        ),
      ),
      onWriteReview: () => wrote += 1,
    );

    inOrder(tester, [
      EventStatusSection,
      EventMoreSection,
      EventPageReviewsSection,
    ]);
    for (final section in [EventWelcomeSection, EventGettingThereSection]) {
      expect(find.byType(section), findsNothing, reason: '$section');
    }
    expect(find.textContaining(' going'), findsNothing);
    await tester.tap(find.text(l10n.reviewsReviewsSectionLabelWriteAReview));
    expect(wrote, 1);
  });
}
