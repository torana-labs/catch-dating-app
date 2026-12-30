import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart'
    show
        watchAttendedEventCardsProvider,
        watchSavedEventCardsProvider,
        watchSignedUpEventCardsProvider;
import 'package:catch_consumer_app/calendar/calendar_screen.dart';
import 'package:catch_consumer_app/home/your_plans_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_platform/routing/route_contract.dart' as app_router;
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// A Wednesday, so the strip's first week has days gone by.
final _now = DateTime(2026, 7, 8, 12);

void main() {
  group('buildYourPlansState', () {
    final run = buildEvent(
      id: 'run',
      startTime: _now.add(const Duration(days: 1)),
      distanceKm: 8,
    );
    final cancelled = buildEvent(
      id: 'cancelled',
      startTime: _now.add(const Duration(hours: 3)),
      status: EventLifecycleStatus.cancelled,
    );
    final supper = buildEvent(
      id: 'supper',
      startTime: _now.add(const Duration(days: 3)),
      distanceKm: 0,
    );
    final gone = buildEvent(
      id: 'gone',
      startTime: _now.subtract(const Duration(days: 1)),
    );
    final saved = buildEvent(
      id: 'saved',
      startTime: _now.add(const Duration(days: 5)),
      distanceKm: 4,
    );
    final state = buildYourPlansState(
      signedUp: guestEventCardsOf([run, cancelled, gone]),
      savedCards: guestEventCardsOf([saved, supper]),
      attended: null,
      now: _now,
    );

    test('keeps bookings gone by as history, latest first', () {
      expect(state.history.map((event) => event.eventId), ['gone']);
      expect(state.booked.map((event) => event.eventId), ['cancelled', 'run']);
    });

    test('counts what is planned, the coming runs and the next booking', () {
      expect(state.planned, 3);
      expect(state.runKm, 12);
      expect(state.next?.eventId, 'run');
    });

    test('lets a day gone by be picked only when it holds a booking', () {
      final yesterday = state.dayFor(_now.subtract(const Duration(days: 1)));
      final twoDaysAgo = state.dayFor(_now.subtract(const Duration(days: 2)));
      expect(yesterday.past, isFalse);
      expect(yesterday.booked, isTrue);
      expect(twoDaysAgo.past, isTrue);
    });

    test('lays the month out in whole weeks, Monday first', () {
      final days = state.monthDays(_now);
      expect(days.length % DateTime.daysPerWeek, 0);
      expect(days.first.date.weekday, DateTime.monday);
      expect(days.last.date.weekday, DateTime.sunday);
      expect(days.first.date, DateTime(2026, 6, 29));
      expect(days.last.date, DateTime(2026, 8, 2));
      expect(
        days.where((day) => day.saved).map((day) => day.date.day),
        containsAll([11, 13]),
      );
    });
  });

  group('CalendarScreen', () {
    testWidgets('shows loading while the auth session resolves', (
      tester,
    ) async {
      await _pumpCalendar(tester, uid: const AsyncLoading<String?>());

      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.text('Nothing booked yet'), findsNothing);
    });

    testWidgets('shows an auth error when the session fails to load', (
      tester,
    ) async {
      await _pumpCalendar(
        tester,
        uid: AsyncError<String?>(Exception('auth failed'), StackTrace.empty),
      );

      expect(find.text('We couldn’t load your plans'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('signed out never reads as an account with no plans', (
      tester,
    ) async {
      await _pumpCalendar(tester, uid: const AsyncData<String?>(null));

      // The router moves a signed-out person to sign-in; until it does, the
      // outline stays.
      expect(find.byType(CatchSkeleton), findsWidgets);
      expect(find.text('Your plans'), findsOneWidget);
      expect(find.text('Nothing booked yet'), findsNothing);
      expect(find.byKey(const ValueKey('your-plans-days')), findsNothing);
    });

    testWidgets('shows bookings, saves and what is planned', (tester) async {
      final run = buildEvent(
        id: 'run',
        startTime: _now.add(const Duration(days: 1)),
        distanceKm: 8,
      );
      final saved = buildEvent(
        id: 'saved',
        startTime: _now.add(const Duration(days: 2)),
        distanceKm: 0,
      );
      await _pumpCalendar(tester, signedUp: [run], saved: [saved]);

      expect(find.text(_title(run)), findsOneWidget);
      expect(find.text(_title(saved)), findsOneWidget);
      expect(
        find.text(
          '2 planned · 8km of running · next '
          '${EventFormatters.shortWeekday(run.startTime)} '
          '${EventFormatters.time(run.startTime)}',
        ),
        findsOneWidget,
      );
    });

    testWidgets('leaves distance out without a run', (tester) async {
      final supper = buildEvent(
        id: 'supper',
        startTime: _now.add(const Duration(days: 1)),
        distanceKm: 0,
      );
      await _pumpCalendar(tester, signedUp: [supper]);

      expect(find.textContaining('of running'), findsNothing);
      expect(find.textContaining('1 planned'), findsOneWidget);
    });

    // The calendar shows once there is a plan; with none at all Your plans is
    // one empty state.
    final july = buildEvent(
      id: 'july',
      startTime: _now.add(const Duration(days: 2)),
    );

    testWidgets('switches between two weeks and the month', (tester) async {
      await _pumpCalendar(tester, signedUp: [july]);

      expect(find.byKey(const ValueKey('your-plans-month')), findsNothing);
      await tester.tap(find.text('Month'));
      await tester.pump();

      expect(find.text('July 2026'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('your-plans-day-8-2')),
        findsOneWidget,
        reason: 'the month ends on a whole week',
      );

      await tester.tap(find.text('2 weeks'));
      await tester.pump();
      expect(find.text('July 2026'), findsNothing);
    });

    testWidgets('steps the month view a month at a time', (tester) async {
      await _pumpCalendar(
        tester,
        signedUp: [july],
        child: CalendarScreen(referenceNow: _now, initialExpanded: true),
      );
      expect(find.text('July 2026'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('your-plans-next-month')));
      await tester.pump();
      expect(find.text('August 2026'), findsOneWidget);

      for (var step = 0; step < 2; step++) {
        await tester.tap(
          find.byKey(const ValueKey('your-plans-previous-month')),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(find.text('June 2026'), findsOneWidget);
    });

    testWidgets('the month opens on the next booking', (tester) async {
      final august = buildEvent(id: 'august', startTime: DateTime(2026, 8, 12));
      await _pumpCalendar(
        tester,
        signedUp: [august],
        child: CalendarScreen(referenceNow: _now, initialExpanded: true),
      );

      expect(find.text('August 2026'), findsOneWidget);
    });

    testWidgets('opens on the month and day it is given', (tester) async {
      await _pumpCalendar(
        tester,
        signedUp: [july],
        child: CalendarScreen(
          referenceNow: _now,
          initialSelectedDate: DateTime(2026, 8, 20),
          initialExpanded: true,
        ),
      );

      expect(find.text('August 2026'), findsOneWidget);
    });

    testWidgets('Today picks today and shows its plans', (tester) async {
      final later = buildEvent(
        id: 'later',
        startTime: _now.add(const Duration(days: 4)),
      );
      await _pumpCalendar(tester, signedUp: [later]);
      expect(find.text(_title(later)), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(CatchTopBar),
          matching: find.text('Today'),
        ),
      );
      await tester.pump();

      expect(find.text(_title(later)), findsNothing);
      expect(find.text('Nothing booked that day'), findsWidgets);
    });

    testWidgets('a day gone by shows the booking on it', (tester) async {
      final gone = buildEvent(
        id: 'gone',
        startTime: _now.subtract(const Duration(days: 1)),
      );
      await _pumpCalendar(
        tester,
        signedUp: [gone],
        child: CalendarScreen(
          referenceNow: _now,
          initialSelectedDate: gone.startTime,
        ),
      );

      expect(find.text(_title(gone)), findsOneWidget);
    });

    testWidgets('opens a plan on the calendar event route', (tester) async {
      final run = buildEvent(
        id: 'run',
        startTime: _now.add(const Duration(days: 1)),
      );
      final router = GoRouter(
        initialLocation: app_router.Routes.calendarScreen.path,
        routes: [
          GoRoute(
            path: app_router.Routes.calendarScreen.path,
            builder: (_, _) => CalendarScreen(referenceNow: _now),
          ),
          GoRoute(
            path: app_router.Routes.calendarEventDetailScreen.path,
            name: app_router.Routes.calendarEventDetailScreen.name,
            builder: (context, state) =>
                Text('Calendar event ${state.pathParameters['eventId']}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await _pumpCalendar(
        tester,
        signedUp: [run],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      );

      await tester.tap(find.text(_title(run)));
      await tester.pump();
      await tester.pump();

      expect(find.text('Calendar event run'), findsOneWidget);
    });
  });
}

Future<void> _pumpCalendar(
  WidgetTester tester, {
  AsyncValue<String?> uid = const AsyncData<String?>('runner-1'),
  List<Event> signedUp = const [],
  List<Event> saved = const [],
  Widget? child,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final screen = child ?? CalendarScreen(referenceNow: _now);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWithValue(uid),
        watchSignedUpEventCardsProvider(
          'runner-1',
        ).overrideWithValue(AsyncData(guestEventCardsOf(signedUp))),
        watchSavedEventCardsProvider(
          'runner-1',
        ).overrideWithValue(AsyncData(guestEventCardsOf(saved))),
        watchAttendedEventCardsProvider(
          'runner-1',
        ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
        organizerNameLookupProvider(
          OrganizerNameLookupQuery([
            for (final event in [...signedUp, ...saved]) event.organizerId,
          ]),
        ).overrideWithValue(const AsyncData(<String, String>{})),
      ],
      child: screen is MaterialApp
          ? screen
          : MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  await tester.pump();
  await tester.pump();
}

String _title(Event event) => guestEventCardOf(event).title;
