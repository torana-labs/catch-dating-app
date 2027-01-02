import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_connections/domain/cross_paths_suggestion.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_explore_card.dart';
import 'package:catch_consumer_app/explore/explore_cross_paths_provider.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_screen.dart';
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_detail_route_transition.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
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

/// A Wednesday noon, so tonight, the weekend and later days are all ahead.
final _now = DateTime(2026, 7, 1, 12);

CityData _city(String name) => cityOptionByName(name)!.toCityData();

ExploreEventItem _item(String id, Organizer organizer, DateTime start) {
  final event = event_test.buildEvent(
    id: id,
    organizerId: organizer.id,
    startTime: start,
    startingPointLat: 19.06,
    startingPointLng: 72.83,
  );
  return ExploreEventItem(
    event: event,
    organizer: organizer,
    status: EventTileStatus.open,
  );
}

ExternalEvent _external(String id, DateTime start) => ExternalEvent(
  id: id,
  canonicalHostId: 'host-external',
  compatibilityOrganizerId: 'club-external',
  title: 'Rooftop social night',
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
      url: 'https://tickets.example/events/rooftop-quiz',
      linkType: 'booking_or_event_page',
      sourceEventKey: 'external-source-key',
      candidateId: 'candidate-external',
      primary: true,
    ),
  ],
);

CrossPathsSuggestion _suggestion({
  required String uid,
  required String eventId,
  required DateTime startTime,
}) => CrossPathsSuggestion.fromCallableData({
  'person': {
    'uid': uid,
    'name': 'Mira Sen',
    'age': 29,
    'gender': 'woman',
    'city': 'in-mh-mumbai',
    'photoUrls': [
      'https://example.com/$uid-1.jpg',
      'https://example.com/$uid-2.jpg',
      'https://example.com/$uid-3.jpg',
    ],
    'promptAnswers': [
      {'prompt': 'A perfect event', 'answer': 'A sunset walk'},
      {'prompt': 'Typical Sunday', 'answer': 'Coffee and a long read'},
      {'prompt': 'Together we could', 'answer': 'Try every new place'},
    ],
    'relationshipGoal': 'relationship',
  },
  'event': {
    'eventId': eventId,
    'organizerId': 'club-people',
    'startTime': startTime.toUtc().toIso8601String(),
    'endTime': startTime
        .add(const Duration(hours: 1))
        .toUtc()
        .toIso8601String(),
    'meetingPoint': 'Carter Road',
    'activityKind': 'socialRun',
    'photoUrl': null,
    'viewerBookingStatus': 'canBookNow',
  },
  'reasonCodes': [
    'attending_event',
    'booking_available',
    'mutual_preferences',
    'showcase_ready',
  ],
  'suggestionToken': 'tttttttttttttttttttttttttttttttttttttttt.$uid',
  'tokenExpiresAt': startTime
      .add(const Duration(days: 1))
      .toUtc()
      .toIso8601String(),
});

class _Harness {
  final pushed = <String>[];
  Uri? openedUri;
}

/// The Filter button inside the search field.
final _filterButton = find.descendant(
  of: find.byKey(const ValueKey('explore-search')),
  matching: find.byType(CatchSearchFilterButton),
);

Future<_Harness> _pumpExplore(
  WidgetTester tester, {
  AsyncValue<ExploreFeedViewModel> feed = const AsyncData(
    ExploreFeedViewModel(items: []),
  ),
  ExploreViewModel organizers = const ExploreViewModel(
    joinedOrganizers: [],
    allOrganizers: [],
  ),
  String? uid,
  CityData? city,
  List<CrossPathsSuggestion> people = const [],
  AsyncValue<List<ExploreEventRecommendation>> forYou = const AsyncData([]),
  bool settle = true,
}) async {
  final harness = _Harness();
  final router = GoRouter(
    initialLocation: '/explore',
    routes: [
      GoRoute(
        path: '/explore',
        name: Routes.exploreScreen.name,
        builder: (_, _) => ExploreScreen(now: _now),
      ),
      GoRoute(
        path: '/explore/map',
        name: Routes.exploreMapScreen.name,
        builder: (_, _) {
          harness.pushed.add('map');
          return const Text('Map route');
        },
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
      GoRoute(
        path: '/organizers/:organizerId',
        name: Routes.organizerDetailScreen.name,
        builder: (_, state) {
          harness.pushed.add(
            'organizer:${state.pathParameters['organizerId']}',
          );
          return const Text('Organiser route');
        },
      ),
      GoRoute(
        path: '/chats/:matchId',
        name: Routes.chatScreen.name,
        builder: (_, state) {
          harness.pushed.add('chat:${state.pathParameters['matchId']}');
          return const Text('Chat route');
        },
      ),
      GoRoute(
        path: Routes.authScreen.path,
        name: Routes.authScreen.name,
        builder: (_, state) {
          harness.pushed.add('auth:${state.uri.queryParameters['from']}');
          return const Text('Sign in route');
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cityListProvider.overrideWith(
          (ref) async => [_city('mumbai'), _city('delhi')],
        ),
        uidProvider.overrideWith((ref) => Stream.value(uid)),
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
        exploreFeedViewModelProvider.overrideWithValue(feed),
        exploreSourceOrganizersProvider.overrideWithValue(
          const AsyncData(<Organizer>[]),
        ),
        exploreCrossPathsSuggestionsProvider.overrideWithValue(
          AsyncData(people),
        ),
        exploreRecommendationsProvider.overrideWithValue(forYou),
        exploreOrganizersViewModelProvider.overrideWithValue(
          AsyncData(organizers),
        ),
        if (city != null)
          selectedExploreCityProvider.overrideWithBuild((ref, _) => city),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        routerConfig: router,
      ),
    ),
  );
  if (settle) {
    await pumpFeatureUi(tester);
  } else {
    await tester.pump();
    await tester.pump();
  }
  return harness;
}

ExploreEventRecommendation _pick(
  String id,
  DateTime start, {
  ExploreRecommendationReason reason = ExploreRecommendationReason.nearby,
  EventFormatSnapshot eventFormat = const EventFormatSnapshot.socialRun(),
}) => ExploreEventRecommendation(
  event: event_test.buildEvent(
    id: id,
    organizerId: 'club-followed',
    startTime: start,
    eventFormat: eventFormat,
  ),
  organizerName: 'Followed club',
  reason: reason,
  score: 1,
);

const _forYou = ValueKey<String>('explore-for-you');

Finder _section(ExploreSectionKind kind) =>
    find.byKey(ValueKey<String>('explore-section-${kind.name}'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExploreScreen', () {
    testWidgets('groups the week into Tonight, weekend and coming up', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-week', name: 'Pace Social');
      await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [
              _item('tonight', organizer, DateTime(2026, 7, 1, 20)),
              _item('saturday', organizer, DateTime(2026, 7, 4, 19)),
            ],
          ),
        ),
      );

      expect(find.text('Explore'), findsOneWidget);
      expect(_section(ExploreSectionKind.tonight), findsOneWidget);
      expect(_section(ExploreSectionKind.thisWeekend), findsOneWidget);
      expect(
        find.descendant(
          of: _section(ExploreSectionKind.tonight),
          matching: find.byKey(const ValueKey('explore-event-tonight')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _section(ExploreSectionKind.thisWeekend),
          matching: find.byKey(const ValueKey('explore-event-saturday')),
        ),
        findsOneWidget,
      );
      // Filter sits in the search field, not in the top bar.
      expect(_filterButton, findsOneWidget);
      expect(find.byKey(const ValueKey('explore-filter-button')), findsNothing);
    });

    testWidgets('Tonight says so when nothing is on', (tester) async {
      final organizer = buildOrganizer(id: 'club-later');
      await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('thursday', organizer, DateTime(2026, 7, 2, 19))],
          ),
        ),
      );

      expect(_section(ExploreSectionKind.tonight), findsOneWidget);
      expect(find.text('Nothing on tonight yet.'), findsOneWidget);
    });

    testWidgets('format chips set the format filter', (tester) async {
      await _pumpExplore(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      expect(container.read(exploreFiltersProvider).format, isNull);

      await tester.tap(find.byKey(const ValueKey('explore-format-run')));
      await tester.pump();
      expect(container.read(exploreFiltersProvider).format, CatchFormat.run);

      await tester.tap(find.byKey(const ValueKey('explore-format-all')));
      await tester.pump();
      expect(container.read(exploreFiltersProvider).format, isNull);
    });

    testWidgets('search sits in the body and updates the query', (
      tester,
    ) async {
      await _pumpExplore(tester);

      final field = find.byKey(const ValueKey('explore-search'));
      expect(field, findsOneWidget);
      await tester.enterText(
        find.descendant(of: field, matching: find.byType(EditableText)),
        'quiz',
      );
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      expect(container.read(exploreSearchQueryProvider), 'quiz');
      expect(find.text('Nothing matches “quiz”'), findsOneWidget);

      await tester.tap(find.widgetWithText(CatchButton, 'Clear search'));
      await tester.pump();
      expect(container.read(exploreSearchQueryProvider), isEmpty);
    });

    testWidgets('expanded windows show one grid with time chips', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final organizer = buildOrganizer(id: 'club-wide');
      await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [
              _item('tonight', organizer, DateTime(2026, 7, 1, 20)),
              _item('saturday', organizer, DateTime(2026, 7, 4, 19)),
            ],
          ),
        ),
      );

      expect(find.byKey(const ValueKey('explore-search')), findsNothing);
      // The top bar holds the search, the filter icon and Map.
      expect(
        find.descendant(
          of: find.byType(CatchTopBar),
          matching: find.byType(CatchSearchField),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('explore-filter-button')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('explore-map')), findsOneWidget);
      expect(find.byType(CatchFloatingAction), findsNothing);
      expect(find.text('Next 7 days in Mumbai · 2 events'), findsOneWidget);
      expect(_section(ExploreSectionKind.tonight), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      await tester.tap(find.byKey(const ValueKey('explore-time-nextWeek')));
      await tester.pump();
      expect(
        container.read(exploreFiltersProvider).timeFilter,
        ExploreTimeFilter.nextWeek,
      );
    });

    testWidgets('a phone reaches the week after, and comes back', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-week');
      await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('saturday', organizer, DateTime(2026, 7, 4, 19))],
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      final more = find.byKey(const ValueKey('explore-week-after'));
      await tester.ensureVisible(more);
      await tester.pump();
      await tester.tap(more);
      await pumpFeatureUi(tester);
      expect(
        container.read(exploreFiltersProvider).timeFilter,
        ExploreTimeFilter.nextWeek,
      );
      expect(more, findsNothing);
      // The days show as a choice of their own, and one tap takes it back.
      await tester.tap(find.byKey(const ValueKey('explore-applied-time')));
      await pumpFeatureUi(tester);
      expect(
        container.read(exploreFiltersProvider).timeFilter,
        ExploreTimeFilter.thisWeek,
      );
    });

    testWidgets('a city that is not live says it opens soon', (tester) async {
      await _pumpExplore(tester, city: _city('delhi'));

      expect(find.text('Delhi NCR opens soon'), findsOneWidget);
      expect(find.byKey(const ValueKey('explore-format-all')), findsNothing);
      // Nothing to filter and nothing to map yet.
      expect(find.byKey(const ValueKey('explore-search')), findsOneWidget);
      expect(_filterButton, findsNothing);
      expect(find.byKey(const ValueKey('explore-map')), findsNothing);
    });

    testWidgets('the Filters button opens the sheet and counts choices', (
      tester,
    ) async {
      await _pumpExplore(tester, uid: 'viewer-1');

      await tester.tap(_filterButton);
      await pumpFeatureUi(tester);
      expect(find.byType(ExploreFilterSheet), findsOneWidget);
      expect(
        find.byKey(const ValueKey('explore-filter-joined')),
        findsOneWidget,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      container.read(exploreFiltersProvider.notifier).toggleHighRatedOnly();
      await pumpFeatureUi(tester);
      Navigator.of(tester.element(find.byType(ExploreFilterSheet))).pop();
      await pumpFeatureUi(tester);

      expect(
        find.descendant(of: _filterButton, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('explore-applied-rating')),
        findsOneWidget,
      );
    });

    testWidgets('signed-out viewers never see following-only', (tester) async {
      await _pumpExplore(tester);

      await tester.tap(_filterButton);
      await pumpFeatureUi(tester);
      expect(find.byType(ExploreFilterSheet), findsOneWidget);
      expect(find.byKey(const ValueKey('explore-filter-joined')), findsNothing);
    });

    testWidgets('an empty filtered week offers to clear the filters', (
      tester,
    ) async {
      await _pumpExplore(tester, uid: 'viewer-1');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      container.read(exploreFiltersProvider.notifier).toggleHighRatedOnly();
      await pumpFeatureUi(tester);

      await tester.ensureVisible(
        find.byKey(const ValueKey('explore-clear-filters')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('explore-clear-filters')));
      await pumpFeatureUi(tester);
      expect(container.read(exploreFiltersProvider).highRatedOnly, isFalse);
    });

    testWidgets('an empty search with filters clears both together', (
      tester,
    ) async {
      await _pumpExplore(tester, uid: 'viewer-1');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExploreScreen)),
      );
      container.read(exploreSearchQueryProvider.notifier).setQuery('nothing');
      container.read(exploreFiltersProvider.notifier).toggleHighRatedOnly();
      await pumpFeatureUi(tester);

      final clear = find.byKey(const ValueKey('explore-clear-search-filters'));
      await tester.ensureVisible(clear);
      await tester.pump();
      await tester.tap(clear);
      await pumpFeatureUi(tester);
      expect(container.read(exploreSearchQueryProvider), isEmpty);
      expect(container.read(exploreFiltersProvider).highRatedOnly, isFalse);
    });

    testWidgets('Cross Paths people open their event with attribution', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-people');
      final harness = await _pumpExplore(
        tester,
        uid: 'viewer-1',
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('with-person', organizer, DateTime(2026, 7, 1, 20))],
          ),
        ),
        people: [
          _suggestion(
            uid: 'person-1',
            eventId: 'with-person',
            startTime: DateTime(2026, 7, 1, 20),
          ),
        ],
      );

      final card = find.byType(CrossPathsExploreCard);
      expect(card, findsOneWidget);
      await tester.ensureVisible(card);
      await tester.pump();
      tester.widget<CrossPathsExploreCard>(card).onEventSelected!();
      await pumpFeatureUi(tester);
      expect(harness.pushed, contains('event:with-person'));
    });

    testWidgets('opening a Catch event pushes its page', (tester) async {
      final organizer = buildOrganizer(id: 'club-open');
      final harness = await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('open-me', organizer, DateTime(2026, 7, 1, 20))],
          ),
        ),
      );

      // The Map button floats over the middle of a tall cover.
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('explore-event-open-me'))) +
            const Offset(24, 24),
      );
      await pumpFeatureUi(tester);

      expect(harness.pushed, contains('event:open-me'));
      expect(find.text('Event open-me'), findsOneWidget);
    });

    testWidgets('an event hosted elsewhere links out, never to a page', (
      tester,
    ) async {
      final harness = await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: const [],
            externalItems: [
              ExploreExternalEventItem(
                event: _external('ext-1', DateTime(2026, 7, 1, 20)),
              ),
            ],
          ),
        ),
      );

      await tester.tap(
        find.byKey(const ValueKey('explore-event-external:ext-1')),
      );
      await tester.pump();

      expect(
        harness.openedUri,
        Uri.parse('https://tickets.example/events/rooftop-quiz'),
      );
      expect(
        harness.pushed.where((route) => route.startsWith('event:')),
        isEmpty,
      );
    });

    testWidgets('the map button opens the map once events are mapped', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-map');
      final harness = await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('mapped', organizer, DateTime(2026, 7, 1, 20))],
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(CatchTopBar),
          matching: find.byKey(const ValueKey('explore-map')),
        ),
        findsNothing,
      );
      expect(find.byType(CatchFloatingAction), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('explore-map')));
      await pumpFeatureUi(tester);
      expect(harness.pushed, contains('map'));
    });

    testWidgets('there is no map button when no event has a place on it', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-unmapped');
      await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [
              ExploreEventItem(
                event: event_test
                    .buildEvent(
                      id: 'unmapped',
                      organizerId: organizer.id,
                      startTime: DateTime(2026, 7, 1, 20),
                    )
                    .copyWith(
                      meetingLocation: null,
                      startingPointLat: null,
                      startingPointLng: null,
                    ),
                organizer: organizer,
                status: EventTileStatus.open,
              ),
            ],
          ),
        ),
      );

      expect(find.byKey(const ValueKey('explore-map')), findsNothing);
    });

    testWidgets('organisers list three, then show the rest in place', (
      tester,
    ) async {
      final organizers = [
        for (var i = 0; i < 5; i++)
          buildOrganizer(id: 'club-$i', name: 'Organiser $i'),
      ];
      final harness = await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('one', organizers.first, DateTime(2026, 7, 2, 19))],
          ),
        ),
        organizers: ExploreViewModel(
          joinedOrganizers: const [],
          allOrganizers: organizers,
        ),
      );

      final list = find.byKey(const ValueKey('explore-organizers'));
      await tester.ensureVisible(list);
      await tester.pump();
      expect(find.text('Organizers in Mumbai'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('explore-organizer-club-3')),
        findsNothing,
      );

      final showAll = find.text('Show all 5 organizers');
      await tester.ensureVisible(showAll);
      await tester.pump();
      await tester.tap(showAll);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('explore-organizer-club-4')),
        findsOneWidget,
      );
      expect(find.text('Show fewer'), findsOneWidget);

      // Signed out, Follow goes to sign-in and comes back to Explore.
      final follow = find.descendant(
        of: find.byKey(const ValueKey('explore-organizer-club-0')),
        matching: find.text('Follow'),
      );
      await tester.ensureVisible(follow);
      await tester.pump();
      await tester.tap(follow);
      await pumpFeatureUi(tester);
      expect(harness.pushed, contains('auth:${Routes.exploreScreen.path}'));
    });

    testWidgets('For you follows Tonight with picks and why each was picked', (
      tester,
    ) async {
      final organizer = buildOrganizer(id: 'club-tonight');
      final harness = await _pumpExplore(
        tester,
        uid: 'viewer-1',
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('tonight', organizer, DateTime(2026, 7, 1, 20))],
          ),
        ),
        forYou: AsyncData([_pick('picked', DateTime(2026, 7, 4, 7))]),
      );

      expect(find.byKey(_forYou), findsOneWidget);
      expect(find.text('For you'), findsOneWidget);
      expect(find.text('Near you'), findsOneWidget);
      expect(
        tester.getTopLeft(_section(ExploreSectionKind.tonight)).dy,
        lessThan(tester.getTopLeft(find.byKey(_forYou)).dy),
      );

      final card = find.byKey(const ValueKey('explore-for-you-picked'));
      await tester.ensureVisible(card);
      await tester.pump();
      await tester.tap(card);
      await pumpFeatureUi(tester);
      expect(harness.pushed, contains('event:picked'));
    });

    testWidgets('a wide window shows a picked event once', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final organizer = buildOrganizer(id: 'club-wide-picks');
      final day = DateTime(2026, 7, 4, 19);
      await _pumpExplore(
        tester,
        uid: 'viewer-1',
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [
              _item('picked', organizer, day),
              _item('other', organizer, day),
            ],
          ),
        ),
        forYou: AsyncData([_pick('picked', day)]),
      );

      expect(find.byKey(const ValueKey('explore-for-you-picked')), findsOne);
      expect(find.byKey(const ValueKey('explore-event-picked')), findsNothing);
      expect(find.text('Next 7 days in Mumbai · 1 event'), findsOneWidget);
    });

    testWidgets('a wide window where every event is picked lists no more', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final tonight = DateTime(2026, 7, 1, 20);
      await _pumpExplore(
        tester,
        uid: 'viewer-1',
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('picked', buildOrganizer(id: 'club-all'), tonight)],
          ),
        ),
        forYou: AsyncData([_pick('picked', tonight)]),
      );

      expect(find.byKey(const ValueKey('explore-for-you-picked')), findsOne);
      expect(find.byType(CatchEventCard), findsOneWidget);
      expect(_section(ExploreSectionKind.tonight), findsNothing);
    });

    testWidgets('For you hides when nothing is picked', (tester) async {
      final organizer = buildOrganizer(id: 'club-tonight');
      await _pumpExplore(
        tester,
        uid: 'viewer-1',
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('tonight', organizer, DateTime(2026, 7, 1, 20))],
          ),
        ),
      );

      expect(find.byKey(_forYou), findsNothing);
      expect(find.text('For you'), findsNothing);
    });

    testWidgets('signed-out viewers never see For you', (tester) async {
      final organizer = buildOrganizer(id: 'club-tonight');
      await _pumpExplore(
        tester,
        feed: AsyncData(
          ExploreFeedViewModel(
            items: [_item('tonight', organizer, DateTime(2026, 7, 1, 20))],
          ),
        ),
        forYou: AsyncData([_pick('picked', DateTime(2026, 7, 4, 7))]),
      );

      expect(find.byKey(_forYou), findsNothing);
    });

    test(
      'For you keeps the picked format and hides when empty or searching',
      () {
        final picks = [
          _pick('run', DateTime(2026, 7, 4, 7)),
          _pick(
            'supper',
            DateTime(2026, 7, 4, 20),
            eventFormat: const EventFormatSnapshot(
              activityKind: ActivityKind.dinner,
              interactionModel: EventInteractionModel.seatedTable,
            ),
          ),
        ];
        final runOnly = exploreForYou(
          picks,
          uid: 'viewer-1',
          filters: const ExploreFilterSelection(format: CatchFormat.run),
          searching: false,
        );
        expect(runOnly!.map((pick) => pick.event.id), ['run']);
        expect(
          exploreForYou(
            picks,
            uid: 'viewer-1',
            filters: const ExploreFilterSelection(format: CatchFormat.games),
            searching: false,
          ),
          isNull,
        );
        expect(
          exploreForYou(
            picks,
            uid: 'viewer-1',
            filters: const ExploreFilterSelection(),
            searching: true,
          ),
          isNull,
        );
      },
    );

    testWidgets('feed errors show Explore error copy', (tester) async {
      await _pumpExplore(
        tester,
        feed: AsyncError(StateError('feed down'), StackTrace.empty),
      );

      expect(find.byType(CatchErrorState), findsOneWidget);
      expect(find.byKey(const ValueKey('explore-search')), findsOneWidget);
    });

    testWidgets('shows a skeleton while the feed loads', (tester) async {
      await _pumpExplore(tester, feed: const AsyncLoading(), settle: false);

      expect(find.byType(CatchSkeleton), findsWidgets);
    });
  });
}
