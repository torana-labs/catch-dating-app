import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart' show watchSavedEventCardsProvider;
import 'package:catch_consumer_app/calendar/saved_events_screen.dart';
import 'package:catch_consumer_app/calendar/saved_events_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/routing/route_contract.dart' as app_router;
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_test;
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('SavedEventsListState', () {
    test('orders upcoming saved events before past saved events', () {
      final now = DateTime(2026, 7, 1, 12);
      final laterUpcoming = GuestEventCard.fromEvent(
        buildEvent(
          id: 'later-upcoming',
          startTime: now.add(const Duration(days: 3)),
        ),
      );
      final nextUpcoming = GuestEventCard.fromEvent(
        buildEvent(
          id: 'next-upcoming',
          startTime: now.add(const Duration(hours: 6)),
        ),
      );
      final recentPast = GuestEventCard.fromEvent(
        buildEvent(
          id: 'recent-past',
          startTime: now.subtract(const Duration(hours: 4)),
        ),
      );
      final olderPast = GuestEventCard.fromEvent(
        buildEvent(
          id: 'older-past',
          startTime: now.subtract(const Duration(days: 4)),
        ),
      );

      final state = SavedEventsListState.from([
        olderPast,
        laterUpcoming,
        recentPast,
        nextUpcoming,
      ], now: now);

      expect(state.upcoming.map((event) => event.eventId), [
        'next-upcoming',
        'later-upcoming',
      ]);
      expect(state.past.map((event) => event.eventId), [
        'recent-past',
        'older-past',
      ]);
      expect(state.next?.eventId, 'next-upcoming');
      expect(state.later.map((event) => event.eventId), ['later-upcoming']);
      expect(state.organizerIds, [
        nextUpcoming.organizerId,
        laterUpcoming.organizerId,
        recentPast.organizerId,
        olderPast.organizerId,
      ]);
    });
  });

  group('SavedEventsScreen', () {
    testWidgets('shows loading while the auth session resolves', (
      tester,
    ) async {
      await _pumpSavedEvents(
        tester,
        uid: const AsyncLoading<String?>(),
        savedEvents: const [],
        child: const SavedEventsScreen(),
      );

      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.text('No saved events yet'), findsNothing);
    });

    testWidgets('shows an auth error when the session fails to load', (
      tester,
    ) async {
      await _pumpSavedEvents(
        tester,
        uid: AsyncError<String?>(Exception('auth failed'), StackTrace.empty),
        savedEvents: const [],
        child: const SavedEventsScreen(),
      );

      expect(find.text('Sign in problem'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('No saved events yet'), findsNothing);
    });

    testWidgets('shows an empty state when there are no saved events', (
      tester,
    ) async {
      await _pumpSavedEvents(
        tester,
        savedEvents: const [],
        child: const SavedEventsScreen(),
      );

      expect(find.text('No saved events yet'), findsOneWidget);
      expect(
        find.text('Save events you want to revisit before booking.'),
        findsOneWidget,
      );
    });

    testWidgets('orders upcoming saved events before past saved events', (
      tester,
    ) async {
      final now = DateTime.now();
      final future = buildEvent(
        id: 'future-event',
        startTime: now.add(const Duration(days: 1)),
        meetingPoint: 'Future Park',
      );
      final past = buildEvent(
        id: 'past-event',
        startTime: now.subtract(const Duration(days: 1)),
        meetingPoint: 'Past Park',
      );

      await _pumpSavedEvents(
        tester,
        savedEvents: [past, future],
        child: SavedEventsScreen(referenceNow: now),
      );
      await tester.pump();

      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('1 event'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Gone by'), findsAtLeastNWidgets(1));
      expect(find.textContaining('Stride Social'), findsNWidgets(2));
      expect(find.text('Nobody sees what you save.'), findsOneWidget);
      expect(
        tester.getTopLeft(find.textContaining('Future Park')).dy,
        lessThan(tester.getTopLeft(find.textContaining('Past Park')).dy),
      );
    });

    testWidgets('a price that moves with demand says From', (tester) async {
      final now = DateTime.now();
      await _pumpSavedEvents(
        tester,
        savedEvents: [
          buildEvent(
            id: 'moving',
            startTime: now.add(const Duration(days: 1)),
            meetingPoint: 'Moving Park',
            priceInPaise: 50000,
            eventPolicy: EventPolicyBundle.demandPricedBalancedSinglesEvent(
              capacityLimit: 20,
              basePriceInPaise: 50000,
              stepAdjustmentInPaise: 5000,
              maxAdjustmentInPaise: 20000,
            ),
          ),
          buildEvent(
            id: 'fixed',
            startTime: now.add(const Duration(days: 2)),
            meetingPoint: 'Fixed Park',
            priceInPaise: 70000,
          ),
        ],
        child: SavedEventsScreen(referenceNow: now),
      );
      await tester.pump();

      expect(find.textContaining('From ₹500'), findsOneWidget);
      expect(find.textContaining('₹700'), findsOneWidget);
      expect(find.textContaining('From ₹700'), findsNothing);
    });

    testWidgets('opens saved event detail from the list', (tester) async {
      final event = buildEvent(
        startTime: DateTime.now().add(const Duration(days: 1)),
        meetingPoint: 'Future Park',
      );
      final router = GoRouter(
        initialLocation: app_router.Routes.savedEventsScreen.path,
        routes: [
          GoRoute(
            path: app_router.Routes.savedEventsScreen.path,
            builder: (_, _) => const SavedEventsScreen(),
          ),
          GoRoute(
            path: app_router.Routes.savedEventDetailScreen.path,
            name: app_router.Routes.savedEventDetailScreen.name,
            builder: (context, state) => Scaffold(
              body: Text(
                'Event detail ${state.pathParameters['organizerId']}/${state.pathParameters['eventId']}',
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await _pumpSavedEvents(
        tester,
        savedEvents: [event],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      );

      await tester.ensureVisible(find.textContaining('Future Park'));
      await tester.pump();
      await tester.tap(find.textContaining('Future Park'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Event detail club-1/event-1'), findsOneWidget);
    });
  });
}

Future<void> _pumpSavedEvents(
  WidgetTester tester, {
  AsyncValue<String?> uid = const AsyncData<String?>('runner-1'),
  required List<Event> savedEvents,
  required Widget child,
}) async {
  final wrapped = child is MaterialApp || child is WidgetsApp
      ? child
      : MaterialApp(theme: AppTheme.light, home: child);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWithValue(uid),
        organizersRepositoryProvider.overrideWith(
          (ref) =>
              organizer_test.FakeOrganizersRepository()
                ..organizersById['club-1'] = buildOrganizer(),
        ),
        watchSavedEventCardsProvider(
          'runner-1',
        ).overrideWithValue(AsyncData(guestEventCardsOf(savedEvents))),
        organizerNameLookupProvider(
          OrganizerNameLookupQuery(
            savedEvents.map((event) => event.organizerId),
          ),
        ).overrideWithValue(
          AsyncData({
            for (final event in savedEvents) event.organizerId: 'Stride Social',
          }),
        ),
      ],
      child: wrapped,
    ),
  );
  await tester.pump();
  await tester.pump();
}
