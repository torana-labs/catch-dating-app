import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/explore/explore_body.dart';
import 'package:catch_consumer_app/explore/explore_cross_paths_provider.dart';
import 'package:catch_consumer_app/explore/explore_screen.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_events/data/external_event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/event_organizer_summary_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart'
    hide buildOrganizer;
import 'package:catch_test_support/organizers_test_helpers.dart'
    hide buildEvent;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What the server lists, and when it answers.
class _Discovery extends Fake
    implements EventDiscoveryRepository, ExternalEventRepository {
  List<Event> events = [];
  int reads = 0;

  /// What the next page brings; null when the first is all there is.
  List<Event>? later;
  Object? failure;

  /// Holds the next answers until it completes.
  Completer<void>? hold;

  @override
  Future<CursorPage<Event, PageCursor<Event>>> fetchDiscoverableEventsPage(
    EventDiscoveryQuery query, {
    PageCursor<Event>? startAfter,
  }) async {
    reads++;
    await hold?.future;
    final failed = failure;
    if (failed != null) throw failed;
    return startAfter == null && later != null
        ? CursorPage(
            items: events,
            nextCursor: PageCursor.after(
              await FakeFirebaseFirestore()
                  .collection('events')
                  .withConverter<Event>(
                    fromFirestore: (_, _) => events.last,
                    toFirestore: (_, _) => const {},
                  )
                  .doc('last')
                  .get(),
            ),
            hasMore: true,
          )
        : CursorPage(
            items: startAfter == null ? events : later!,
            hasMore: false,
          );
  }

  @override
  Future<CursorPage<ExternalEvent, PageCursor<ExternalEvent>>>
  fetchDiscoverableExternalEventsPage(
    ExternalEventDiscoveryQuery query, {
    PageCursor<ExternalEvent>? startAfter,
  }) async => const CursorPage(items: [], hasMore: false);
}

void main() {
  final organizer = buildOrganizer(id: 'club-week', name: 'Pace Social');
  late _Discovery server;
  late DateTime now;
  late ValueNotifier<bool> onScreen;

  Event event(String id, DateTime start) => eventsCarrying(organizer, [
    buildEvent(id: id, organizerId: organizer.id, startTime: start),
  ]).single;
  Finder card(String id) => find.byKey(ValueKey('explore-event-$id'));

  setUp(() {
    now = DateTime(2026, 7, 1, 12, 10);
    onScreen = ValueNotifier(true);
    addTearDown(onScreen.dispose);
    server = _Discovery()..events = [event('friday', DateTime(2026, 7, 3, 19))];
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appClockProvider.overrideWithValue(AppClock.custom(() => now)),
          cityListProvider.overrideWith(
            (ref) async => [cityOptionByName('mumbai')!.toCityData()],
          ),
          uidProvider.overrideWith((ref) => Stream.value(null)),
          appAnalyticsProvider.overrideWithValue(
            AppAnalytics(shouldCollect: false),
          ),
          eventDiscoveryRepositoryProvider.overrideWithValue(server),
          externalEventRepositoryProvider.overrideWithValue(server),
          exploreSourceOrganizersProvider.overrideWithValue(
            const AsyncData(<Organizer>[]),
          ),
          exploreOrganizersViewModelProvider.overrideWithValue(
            const AsyncData(
              ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
            ),
          ),
          exploreCrossPathsSuggestionsProvider.overrideWithValue(
            const AsyncData([]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: catchNoticeOverlayBuilder,
          // The tab bar keeps a hidden tab like this.
          home: ValueListenableBuilder(
            valueListenable: onScreen,
            builder: (_, visible, child) =>
                TickerMode(enabled: visible, child: child!),
            child: const ExploreScreen(),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(card('friday'), findsOneWidget);
    expect(server.reads, 1);
  }

  /// The spinner settles in or out, frame by frame.
  Future<void> spin(WidgetTester tester) async {
    for (var frame = 0; frame < 10; frame++) {
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    }
  }

  Future<void> pull(WidgetTester tester) async {
    await tester.flingFrom(const Offset(400, 200), const Offset(0, 350), 1000);
    await spin(tester);
  }

  Future<void> leaveAndReturn(WidgetTester tester, Duration away) async {
    onScreen.value = false;
    await tester.pump();
    now = now.add(away);
    onScreen.value = true;
    await pumpFeatureUi(tester);
  }

  testWidgets('a pull reads again and keeps the events meanwhile', (
    tester,
  ) async {
    await pump(tester);
    server
      ..hold = Completer()
      ..events = [
        event('friday', DateTime(2026, 7, 3, 19)),
        event('new', DateTime(2026, 7, 3, 20)),
      ];
    await pull(tester);
    expect(server.reads, 2);
    expect(card('friday'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);

    server.hold!.complete();
    await spin(tester);
    expect(card('new'), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('a pull that fails keeps the events and says so', (tester) async {
    await pump(tester);
    server.failure = StateError('offline');
    await pull(tester);
    expect(server.reads, 2);
    expect(card('friday'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ExploreBody),
        matching: find.byType(CatchNotice),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the list ends in a row that brings more, or says why not', (
    tester,
  ) async {
    server.later = [event('later', DateTime(2026, 7, 4, 19))];
    await pump(tester);
    final more = find.byKey(const ValueKey('explore-load-more'));
    Future<void> tapMore() async {
      await tester.ensureVisible(more);
      await pumpFeatureUi(tester);
      await tester.tap(more);
      await pumpFeatureUi(tester);
    }

    server.failure = StateError('offline');
    await tapMore();
    expect(
      find.descendant(
        of: more,
        matching: find.text('Something went wrong. Try again.'),
      ),
      findsOneWidget,
    );
    expect(card('friday'), findsOneWidget);

    // Another list has not failed, so it does not say so.
    server.failure = null;
    final filters = ProviderScope.containerOf(
      tester.element(find.byType(ExploreScreen)),
    ).read(exploreFiltersProvider.notifier);
    filters.setTimeFilter(ExploreTimeFilter.nextWeek);
    await pumpFeatureUi(tester);
    expect(find.text('Something went wrong. Try again.'), findsNothing);
    filters.setTimeFilter(defaultExploreTimeFilter);
    await pumpFeatureUi(tester);

    await tapMore();
    expect(card('later'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('a filter that leaves nothing so far still offers the rest', (
    tester,
  ) async {
    server.later = [event('later', DateTime(2026, 7, 4, 19))];
    await pump(tester);
    ProviderScope.containerOf(
      tester.element(find.byType(ExploreScreen)),
    ).read(exploreFiltersProvider.notifier).setFormat(CatchFormat.dinner);
    await pumpFeatureUi(tester);
    final more = find.byKey(const ValueKey('explore-load-more'));
    expect(card('friday'), findsNothing);
    expect(more, findsOneWidget);

    await tester.ensureVisible(more);
    await pumpFeatureUi(tester);
    await tester.tap(more);
    await pumpFeatureUi(tester);
    expect(more, findsNothing);
    expect(find.byType(CatchEmptyState), findsOneWidget);
  });

  testWidgets('coming back to the tab reads again only when it is stale', (
    tester,
  ) async {
    await pump(tester);
    await leaveAndReturn(tester, const Duration(minutes: 1));
    expect(server.reads, 1);

    await leaveAndReturn(tester, const Duration(minutes: 2));
    expect(server.reads, 2);
    expect(card('friday'), findsOneWidget);
  });

  testWidgets('coming back to the app the next day lists that day', (
    tester,
  ) async {
    await pump(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 7, 4, 9);
    server.events = [event('sunday', DateTime(2026, 7, 5, 19))];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpFeatureUi(tester);
    expect(server.reads, 2);
    expect(card('sunday'), findsOneWidget);
    expect(card('friday'), findsNothing);
  });
}
