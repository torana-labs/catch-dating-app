import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_dating_app/contexts/discovery/data/city_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/external_event.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_dating_app/pages/event/event_detail_route_transition.dart';
import 'package:catch_dating_app/pages/event/tiles/event_tile_data.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_test;
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import 'explore_device_location_fakes.dart';

final _now = DateTime(2026, 7, 1, 12);

ExploreEventItem _item(String id, Organizer organizer, String place) =>
    ExploreEventItem(
      event: event_test.buildEvent(
        id: id,
        organizerId: organizer.id,
        meetingPoint: place,
        startTime: DateTime(2026, 7, 2, 19),
      ),
      organizer: organizer,
      status: EventTileStatus.open,
    );

ExternalEvent _external() {
  final start = DateTime(2026, 7, 3, 19);
  return ExternalEvent(
    id: 'external-map',
    canonicalHostId: 'host-external',
    compatibilityOrganizerId: 'club-external',
    title: 'Harbour social night',
    description: 'A reviewed external event.',
    startTime: start,
    endTime: start.add(const Duration(hours: 2)),
    meetingPoint: 'Harbour Steps',
    latitude: 19.0435,
    longitude: 72.8204,
    activityKind: ActivityKind.singlesMixer,
    interactionModel: EventInteractionModel.freeFormMixer,
    status: 'active',
    publicationStatus: 'public',
    citySlug: 'mumbai',
    externalLinks: const [
      ExternalEventLink(
        platform: 'ticketsite',
        url: 'https://tickets.example/events/harbour-social',
        linkType: 'booking_or_event_page',
        sourceEventKey: 'external-source-key',
        candidateId: 'candidate-external',
        primary: true,
      ),
    ],
  );
}

class _Harness {
  final pushed = <String>[];
  Uri? openedUri;
}

Future<_Harness> _pumpMap(
  WidgetTester tester, {
  required ExploreFeedViewModel Function() feed,
  String? initialSelectedEventId,
  DeviceLocation Function() location = NoDeviceLocation.new,
}) async {
  final harness = _Harness();
  final router = GoRouter(
    initialLocation: '/explore/map',
    routes: [
      GoRoute(
        path: '/explore',
        name: Routes.exploreScreen.name,
        builder: (_, _) {
          harness.pushed.add('explore');
          return const Text('Explore route');
        },
      ),
      GoRoute(
        path: '/explore/map',
        name: Routes.exploreMapScreen.name,
        builder: (_, _) => ExploreMapScreen(
          enableNetworkTiles: false,
          initialSelectedEventId: initialSelectedEventId,
          now: _now,
        ),
      ),
      GoRoute(
        path: '/events/:organizerId/:eventId',
        name: Routes.eventDetailScreen.name,
        builder: (_, state) {
          final extra = state.extra as EventDetailRouteExtra?;
          harness.pushed.add('event:${state.pathParameters['eventId']}');
          return Text('Event ${extra?.initialEvent?.id}');
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cityListProvider.overrideWith(
          (ref) async => [cityOptionByName('mumbai')!.toCityData()],
        ),
        deviceLocationProvider.overrideWith(location),
        appAnalyticsProvider.overrideWithValue(
          AppAnalytics(shouldCollect: false),
        ),
        externalUrlLauncherProvider.overrideWithValue((
          Uri uri, {
          LaunchMode mode = LaunchMode.platformDefault,
        }) async {
          harness.openedUri = uri;
          return true;
        }),
        exploreFeedViewModelProvider.overrideWith((ref) => AsyncData(feed())),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        routerConfig: router,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return harness;
}

Finder _sheet(String eventId) =>
    find.byKey(ValueKey<String>('explore-map-sheet-$eventId'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExploreMapScreen', () {
    testWidgets('names the window and city in its top bar', (tester) async {
      final organizer = buildOrganizer(id: 'club-title');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-title', organizer, 'Carter Road')],
        ),
      );

      expect(find.text('This week in Mumbai'), findsOneWidget);
      expect(find.bySemanticsLabel('Select Carter Road'), findsOneWidget);
      // The map has no distance ring or distance control any more.
      expect(find.byType(CatchDistanceOverlay), findsNothing);
    });

    testWidgets('a pin opens the sheet before the event page', (tester) async {
      final organizer = buildOrganizer(id: 'club-pin', name: 'Pace Social');
      final harness = await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-pin', organizer, 'Race Course Road gate')],
        ),
      );

      expect(_sheet('event-pin'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Select Race Course Road gate'));
      await tester.pump(CatchMotion.fast);

      expect(_sheet('event-pin'), findsOneWidget);
      expect(harness.pushed, isEmpty);

      await tester.tap(find.widgetWithText(CatchButton, 'See the event'));
      await pumpFeatureUi(tester);
      expect(harness.pushed, ['event:event-pin']);
      expect(find.text('Event event-pin'), findsOneWidget);
    });

    testWidgets('directions open the maps app for the picked event', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-directions');
      final harness = await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-directions', organizer, 'Bandstand Steps')],
        ),
        initialSelectedEventId: 'event-directions',
      );

      expect(_sheet('event-directions'), findsOneWidget);
      await tester.tap(find.widgetWithText(CatchButton, 'Directions'));
      await tester.pump();
      expect(harness.openedUri, isNotNull);
    });

    testWidgets('an event hosted elsewhere opens its source', (tester) async {
      final harness = await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: const [],
          externalItems: [ExploreExternalEventItem(event: _external())],
        ),
      );

      await tester.tap(find.bySemanticsLabel('Select Harbour Steps'));
      await tester.pump(CatchMotion.fast);

      expect(_sheet('external-external-map'), findsOneWidget);
      expect(find.text('Harbour social night'), findsOneWidget);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is CatchButton && widget.label.startsWith('Open on '),
        ),
      );
      await tester.pump();

      expect(
        harness.openedUri,
        Uri.parse('https://tickets.example/events/harbour-social'),
      );
      expect(harness.pushed, isEmpty);
    });

    testWidgets('the sheet closes when a refresh drops its event', (
      tester,
    ) async {
      var keepEvent = true;
      final organizer = buildOrganizer(id: 'club-refresh');
      final item = _item('event-refresh', organizer, 'Refresh Point');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(items: keepEvent ? [item] : const []),
        initialSelectedEventId: 'event-refresh',
      );
      expect(_sheet('event-refresh'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreMapScreen)),
      );
      keepEvent = false;
      container.invalidate(exploreFeedViewModelProvider);
      await tester.pump();
      await pumpFeatureUi(tester);

      expect(_sheet('event-refresh'), findsNothing);
    });

    testWidgets('the distance control cycles the ring once located', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-ring');
      await _pumpMap(
        tester,
        location: FixedDeviceLocation.new,
        feed: () => ExploreFeedViewModel(
          items: [_item('ring-event', organizer, 'Carter Road')],
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreMapScreen)),
      );
      final control = find.byKey(const ValueKey('explore-map-distance'));
      expect(
        container.read(exploreFiltersProvider).distanceFilter,
        ExploreDistanceFilter.any,
      );
      expect(find.byType(CatchDistanceOverlay), findsNothing);

      for (final (filter, km) in [
        (ExploreDistanceFilter.oneKm, 1),
        (ExploreDistanceFilter.threeKm, 3),
        (ExploreDistanceFilter.fiveKm, 5),
        (ExploreDistanceFilter.tenKm, 10),
      ]) {
        await tester.tap(control);
        await pumpFeatureUi(tester);
        expect(container.read(exploreFiltersProvider).distanceFilter, filter);
        expect(find.text('Within $km km'), findsOneWidget);
      }

      await tester.tap(control);
      await pumpFeatureUi(tester);
      expect(
        container.read(exploreFiltersProvider).distanceFilter,
        ExploreDistanceFilter.any,
      );
      expect(find.byType(CatchDistanceOverlay), findsNothing);
    });

    testWidgets('browsing goes on when location is unavailable', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-no-location');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('no-location-event', organizer, 'Carter Road')],
        ),
      );

      expect(find.text('Use my location'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('explore-map-distance')));
      await pumpFeatureUi(tester);

      expect(
        find.text('Location is unavailable. You can still browse the map.'),
        findsOneWidget,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreMapScreen)),
      );
      expect(
        container.read(exploreFiltersProvider).distanceFilter,
        ExploreDistanceFilter.any,
      );
      expect(find.byType(CatchDistanceOverlay), findsNothing);
    });

    testWidgets('the list button returns to Explore', (tester) async {
      final organizer = buildOrganizer(id: 'club-back');
      final harness = await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-back', organizer, 'Back Point')],
        ),
      );

      await tester.tap(find.byKey(const ValueKey('explore-map-list')));
      await pumpFeatureUi(tester);
      expect(harness.pushed, contains('explore'));
    });
  });
}
