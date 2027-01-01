import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_detail_route_transition.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_pages/event_map/widgets/event_map_card.dart';
import 'package:catch_pages/event_map/widgets/event_pins_map.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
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
  ExploreFeedViewModel Function()? feed,
  Object? failure,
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
        exploreFeedViewModelProvider.overrideWith(
          (ref) => failure == null
              ? AsyncData(feed!())
              : AsyncError(failure, StackTrace.empty),
        ),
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

Finder _tooltip(String message) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && widget.message == message,
);

void _usePhone(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Finder _sheet(String eventId) =>
    find.byKey(ValueKey<String>('explore-map-sheet-$eventId'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExploreMapScreen', () {
    testWidgets('floats its title, back and list over a full map', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-title');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-title', organizer, 'Carter Road')],
        ),
      );

      // The one top bar, with no ground of its own, so the map is the screen.
      expect(find.byType(CatchTopBar), findsOneWidget);
      expect(find.text('This week in Mumbai'), findsOneWidget);
      expect(
        tester
            .widget<AnimatedOpacity>(
              find
                  .ancestor(
                    of: find.text('This week in Mumbai'),
                    matching: find.byType(AnimatedOpacity),
                  )
                  .first,
            )
            .opacity,
        1,
      );
      expect(
        tester.getSemantics(find.text('This week in Mumbai')),
        isSemantics(isHeader: true),
      );
      expect(_tooltip('Back to Explore'), findsOneWidget);
      expect(find.bySemanticsLabel('Show as a list'), findsOneWidget);
      expect(tester.getTopLeft(find.byType(EventPinsMap)), Offset.zero);
      expect(find.text('Social run · Thu'), findsOneWidget);
      expect(find.bySemanticsLabel('Select Carter Road'), findsOneWidget);
      // The map has no distance ring or distance control any more.
      expect(find.byType(CatchDistanceOverlay), findsNothing);
    });

    testWidgets('a desktop window keeps its top bar', (tester) async {
      tester.view
        ..physicalSize = const Size(1280, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final organizer = buildOrganizer(id: 'club-wide');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-wide', organizer, 'Carter Road')],
        ),
      );

      expect(find.byType(CatchTopBar), findsOneWidget);
      expect(find.byKey(const ValueKey('explore-map-list')), findsOneWidget);
    });

    testWidgets('the location control sits above the event card', (
      tester,
    ) async {
      _usePhone(tester);
      final organizer = buildOrganizer(id: 'club-card');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-card', organizer, 'Carter Road')],
        ),
      );
      final control = find.byKey(const ValueKey('explore-map-distance'));
      final overview = find.byKey(const ValueKey('explore-map-overview'));
      expect(tester.getRect(control).bottom, 844 - CatchSpacing.s4);
      expect(
        tester.getRect(overview).bottom,
        tester.getRect(control).top - CatchSpacing.s2,
      );

      await tester.tap(overview);
      await pumpFeatureUi(tester);
      await tester.tap(find.bySemanticsLabel('Select Carter Road'));
      await pumpFeatureUi(tester);
      final card = tester.getRect(
        find
            .ancestor(
              of: find.byKey(const ValueKey('explore-map-open')),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).borderRadius ==
                        BorderRadius.circular(CatchRadius.xl),
              ),
            )
            .evaluate()
            .map((element) => find.byWidget(element.widget))
            .single,
      );
      expect(tester.getRect(control).bottom, card.top - CatchSpacing.s4);
      expect(card.left, CatchSpacing.s4);
      expect(card.right, 390 - CatchSpacing.s4);
      expect(card.bottom, 844 - CatchSpacing.s4);
    });

    testWidgets('the card stacks its buttons when they do not fit', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-stack');
      for (final (size, scale, sideBySide) in [
        // The test font is far wider than the app's, so the wide case is a
        // wide phone window; the pictures show 390 side by side.
        (const Size(560, 844), 1.0, true),
        (const Size(320, 640), 1.0, false),
        (const Size(560, 844), 2.0, false),
        (const Size(320, 640), 2.0, false),
      ]) {
        _usePhone(tester, size: size, textScale: scale);
        await _pumpMap(
          tester,
          feed: () => ExploreFeedViewModel(
            items: [_item('event-stack', organizer, 'Carter Road')],
          ),
          initialSelectedEventId: 'event-stack',
        );

        final open = tester.getRect(
          find.byKey(const ValueKey('explore-map-open')),
        );
        final directions = tester.getRect(
          find.byKey(const ValueKey('explore-map-directions')),
        );
        expect(
          open.top == directions.top,
          sideBySide,
          reason: '$size at ${scale}x',
        );
        expect(tester.takeException(), isNull, reason: '$size at ${scale}x');
      }
    });

    testWidgets('a wide window keeps the card at a phone\'s width', (
      tester,
    ) async {
      _usePhone(tester, size: const Size(1280, 800));
      final organizer = buildOrganizer(id: 'club-side');
      await _pumpMap(
        tester,
        feed: () => ExploreFeedViewModel(
          items: [_item('event-side', organizer, 'Carter Road')],
        ),
        initialSelectedEventId: 'event-side',
      );
      final card = tester.getRect(
        find.descendant(
          of: _sheet('event-side'),
          matching: find.byType(CatchSheet),
        ),
      );
      expect(card.width, CatchLayout.mapCardMaxWidth);
      expect(card.left, CatchSpacing.s4);
      expect(card.bottom, 800 - CatchSpacing.s4);
    });

    testWidgets('a map that failed offers only to read it again', (
      tester,
    ) async {
      _usePhone(tester);
      await _pumpMap(tester, failure: StateError('no feed'));
      expect(find.text('The map didn’t load'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byKey(const ValueKey('explore-map-distance')), findsNothing);
      expect(find.byKey(const ValueKey('explore-map-overview')), findsNothing);
    });

    testWidgets('a map without events says so on its card and widens', (
      tester,
    ) async {
      _usePhone(tester);
      await _pumpMap(tester, feed: () => const ExploreFeedViewModel(items: []));
      final card = find.byType(EventMapCard);
      Finder onCard(String text) =>
          find.descendant(of: card, matching: find.text(text));

      expect(onCard('Nothing on in Mumbai yet'), findsOneWidget);
      expect(onCard('New events show up here.'), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(CatchButton)),
        findsNothing,
      );

      final filters = ProviderScope.containerOf(
        tester.element(find.byType(ExploreMapScreen)),
      ).read(exploreFiltersProvider.notifier);
      filters.toggleHighRatedOnly();
      await pumpFeatureUi(tester);
      expect(onCard('Nothing matches your filters'), findsOneWidget);
      await tester.tap(onCard('Clear filters'));
      await pumpFeatureUi(tester);
      expect(onCard('Nothing on in Mumbai yet'), findsOneWidget);

      filters.setDistanceFilter(ExploreDistanceFilter.oneKm);
      await pumpFeatureUi(tester);
      expect(onCard('No events within 1 km'), findsOneWidget);
      expect(onCard('Look within 3 km'), findsOneWidget);
      await tester.tap(onCard('Show all'));
      await pumpFeatureUi(tester);
      expect(onCard('Nothing on in Mumbai yet'), findsOneWidget);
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
      // Once located, the control always shows the value a tap changes.
      expect(
        find.descendant(of: control, matching: find.text('Distance')),
        findsOneWidget,
      );
      expect(find.text('Any'), findsOneWidget);
      expect(_tooltip('Distance, Any. Tap to change'), findsOneWidget);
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
        // The button says it once; the ring has no words.
        expect(find.text('Within $km km'), findsNothing);
        // The value alone; the tooltip keeps the full meaning.
        expect(find.text('$km km'), findsOneWidget);
        expect(
          find.descendant(of: control, matching: find.text('Distance')),
          findsNothing,
        );
        expect(_tooltip('Distance, $km km. Tap to change'), findsOneWidget);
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

      expect(_tooltip('Use my location'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Use my location to set a distance'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('explore-map-distance')));
      await pumpFeatureUi(tester);

      expect(
        find.text(
          'We can’t find where you are. You can still look around the map.',
        ),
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
