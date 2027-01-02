import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/domain/viewer_event_availability.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_consumer_app/explore/explore_organizer_display_state.dart';
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_discovery/data/explore_search_repository.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_discovery/domain/saved_event.dart';
import 'package:catch_events/data/external_event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/event_organizer_summary_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_test;
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

CityData _city(String name) => cityOptionByName(name)!.toCityData();

String get _mumbaiMarketId => _city('mumbai').effectiveMarketId;

OrganizerFollow _membership({
  required String organizerId,
  String uid = 'runner-1',
}) => OrganizerFollow(
  id: organizerFollowId(organizerId: organizerId, uid: uid),
  organizerId: organizerId,
  uid: uid,
  status: OrganizerFollowStatus.active,
  followedAt: DateTime(2026),
);

ExploreEventItem _exploreItem({
  required String id,
  required Organizer organizer,
  required DateTime startTime,
  bool isJoinedOrganizerMember = false,
  int? bookedCount,
  int priceInPaise = 0,
  double? distanceFromUserKm,
  ViewerEventAvailability? availability,
  double startingPointLat = 19.0608,
  double startingPointLng = 72.8365,
}) {
  final event = buildEvent(
    id: id,
    organizerId: organizer.id,
    startTime: startTime,
    bookedCount: bookedCount,
    priceInPaise: priceInPaise,
  );
  return ExploreEventItem(
    event: event.copyWith(
      meetingLocation: EventMeetingLocation(
        name: event.meetingPoint,
        latitude: startingPointLat,
        longitude: startingPointLng,
      ),
      startingPointLat: startingPointLat,
      startingPointLng: startingPointLng,
    ),
    organizer: organizer,
    availability: availability,
    isJoinedOrganizerMember: isJoinedOrganizerMember,
    distanceFromUserKm: distanceFromUserKm,
  );
}

void main() {
  group('Explore state', () {
    test('time filters define discovery windows', () {
      final now = DateTime(2026, 7, 1, 14);

      final tonight = exploreTimeWindowFor(ExploreTimeFilter.tonight, now);
      expect(tonight.start, DateTime(2026, 7, 1, 18));
      expect(tonight.end, DateTime(2026, 7, 2, 3));

      final thisWeek = exploreTimeWindowFor(ExploreTimeFilter.thisWeek, now);
      expect(thisWeek.start, now);
      expect(thisWeek.end, now.add(const Duration(days: 7)));

      final nextWeek = exploreTimeWindowFor(ExploreTimeFilter.nextWeek, now);
      expect(nextWeek.start, thisWeek.end);
      expect(nextWeek.end, now.add(const Duration(days: 14)));

      // Tonight and this week share one server window; next week has its own.
      expect(
        exploreQueryWindowFor(ExploreTimeFilter.tonight, now),
        isA<ExploreTimeWindow>()
            .having((window) => window.start, 'start', now)
            .having(
              (window) => window.end,
              'end',
              thisWeek.end.add(const Duration(hours: 1)),
            ),
      );
      // Within the hour the window holds still and covers what is shown.
      final later = now.add(const Duration(minutes: 59));
      final read = exploreQueryWindowFor(ExploreTimeFilter.thisWeek, later);
      expect(read.start, now);
      expect(
        read.end.isAfter(
          exploreTimeWindowFor(ExploreTimeFilter.thisWeek, later).end,
        ),
        isTrue,
      );
      expect(
        exploreQueryWindowFor(ExploreTimeFilter.nextWeek, now).start,
        nextWeek.start,
      );

      // Just after midnight, tonight is still the evening that began before.
      final lateNight = DateTime(2026, 7, 2, 1);
      expect(
        exploreTimeWindowFor(ExploreTimeFilter.tonight, lateNight).start,
        DateTime(2026, 7, 1, 18),
      );
    });

    test('Explore opens on this week with every format', () {
      const filters = ExploreFilterSelection();
      expect(filters.timeFilter, ExploreTimeFilter.thisWeek);
      expect(filters.format, isNull);
      expect(filters.hasActiveFilters, isFalse);
      expect(
        filters.copyWith(format: CatchFormat.run).hasActiveFilters,
        isTrue,
      );
      expect(
        filters.copyWith(format: CatchFormat.run).copyWith(format: null),
        filters,
      );
    });

    test('exploreWeekendWindow runs Friday evening to Monday morning', () {
      // Wednesday: the coming weekend.
      final wednesday = exploreWeekendWindow(DateTime(2026, 7, 1, 12));
      expect(wednesday.start, DateTime(2026, 7, 3, 18));
      expect(wednesday.end, DateTime(2026, 7, 6, 3));

      // Saturday: the weekend under way.
      final saturday = exploreWeekendWindow(DateTime(2026, 7, 4, 12));
      expect(saturday.start, DateTime(2026, 7, 3, 18));
    });

    test('ExploreMapLauncherState hides until mapped supply is loaded', () {
      final organizer = buildOrganizer(id: 'map-club');
      final city = _city('mumbai');
      final loading = ExploreState.from(
        city: city,
        filters: const ExploreFilterSelection(),
        query: '',
        feed: const CatchAsyncState.loading(),
        organizers: const CatchAsyncState.loading(),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: null,
      );
      expect(loading.status, ExploreStatus.loading);
      expect(loading.mappableCount, 0);

      final loaded = ExploreState.from(
        city: city,
        filters: const ExploreFilterSelection(),
        query: '',
        feed: CatchAsyncState.data(
          ExploreFeedViewModel(
            items: [
              _exploreItem(
                id: 'mapped',
                organizer: organizer,
                startTime: DateTime(2026, 7, 1, 19),
              ),
            ],
          ),
        ),
        organizers: const CatchAsyncState.loading(),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: null,
      );
      expect(loaded.status, ExploreStatus.content);
      expect(loaded.mappableCount, 1);
    });

    test('ExploreState groups the week into Tonight, weekend and later', () {
      final organizer = buildOrganizer(id: 'week-club');
      final now = DateTime(2026, 7, 1, 12); // Wednesday
      ExploreEventItem item(String id, DateTime start) =>
          _exploreItem(id: id, organizer: organizer, startTime: start);
      final state = ExploreState.from(
        city: _city('mumbai'),
        filters: const ExploreFilterSelection(),
        query: '',
        feed: CatchAsyncState.data(
          ExploreFeedViewModel(
            items: [
              item('saturday', DateTime(2026, 7, 4, 19)),
              item('thursday', DateTime(2026, 7, 2, 19)),
              item('tonight', DateTime(2026, 7, 1, 20)),
            ],
          ),
        ),
        organizers: const CatchAsyncState.loading(),
        now: now,
        authResolved: true,
        uid: null,
      );

      expect(state.sections.map((section) => section.kind), [
        ExploreSectionKind.tonight,
        ExploreSectionKind.comingUp,
        ExploreSectionKind.thisWeekend,
      ]);
      expect(state.sections.first.entries.single.id, 'tonight');
      expect(state.sections[1].entries.single.id, 'thursday');
      expect(state.sections[2].entries.single.id, 'saturday');
    });

    test('ExploreState shows each event once, and a search as one list', () {
      final organizer = buildOrganizer(id: 'week-club');
      final now = DateTime(2026, 7, 1, 12); // Wednesday
      ExploreEventItem item(String id, DateTime start) =>
          _exploreItem(id: id, organizer: organizer, startTime: start);
      final tonight = item('tonight', DateTime(2026, 7, 1, 20));
      final thursday = item('thursday', DateTime(2026, 7, 2, 19));
      final saturday = item('saturday', DateTime(2026, 7, 4, 19));
      ExploreState state({String query = ''}) => ExploreState.from(
        city: _city('mumbai'),
        filters: const ExploreFilterSelection(),
        query: query,
        feed: CatchAsyncState.data(
          ExploreFeedViewModel(items: [saturday, thursday, tonight]),
        ),
        organizers: const CatchAsyncState.loading(),
        recommendations: CatchAsyncState.data([
          for (final pick in [tonight, thursday])
            ExploreEventRecommendation(
              event: pick.event,
              organizerName: organizer.name,
              reason: ExploreRecommendationReason.nearby,
              score: 1,
            ),
        ]),
        now: now,
        authResolved: true,
        uid: 'runner-1',
      );

      final week = state();
      expect(week.forYou!.map((pick) => pick.event.id), ['thursday']);
      expect(week.sections.map((section) => section.kind), [
        ExploreSectionKind.tonight,
        ExploreSectionKind.thisWeekend,
      ]);
      // The wide window lists every event in one grid beside the picks.
      expect(week.allForYou, hasLength(2));
      expect(week.entries, hasLength(3));

      final search = state(query: 'run');
      expect(search.sections.single.kind, ExploreSectionKind.window);
      expect(search.sections.single.entries, hasLength(3));
      expect(search.forYou, isNull);
    });

    test('ExploreState keeps Tonight even when nothing is on', () {
      final organizer = buildOrganizer(id: 'later-club');
      final state = ExploreState.from(
        city: _city('mumbai'),
        filters: const ExploreFilterSelection(),
        query: '',
        feed: CatchAsyncState.data(
          ExploreFeedViewModel(
            items: [
              _exploreItem(
                id: 'thursday',
                organizer: organizer,
                startTime: DateTime(2026, 7, 2, 19),
              ),
            ],
          ),
        ),
        organizers: const CatchAsyncState.loading(),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: null,
      );
      expect(state.sections.first.kind, ExploreSectionKind.tonight);
      expect(state.sections.first.entries, isEmpty);
    });

    test('ExploreState says launching soon for a city that is not live', () {
      final waitlist = _city('delhi');
      expect(exploreCityIsLaunching(waitlist), isTrue);
      expect(exploreCityIsLaunching(_city('mumbai')), isFalse);

      final state = ExploreState.from(
        city: waitlist,
        filters: const ExploreFilterSelection(),
        query: '',
        feed: const CatchAsyncState.loading(),
        organizers: const CatchAsyncState.loading(),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: null,
      );
      expect(state.status, ExploreStatus.launching);
    });

    test('ExploreState is empty with no events and no organisers', () {
      final state = ExploreState.from(
        city: _city('mumbai'),
        filters: const ExploreFilterSelection(),
        query: 'quiz',
        feed: const CatchAsyncState.data(ExploreFeedViewModel(items: [])),
        organizers: const CatchAsyncState.data(
          ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
        ),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: null,
      );
      expect(state.status, ExploreStatus.empty);
      expect(state.searching, isTrue);
    });

    test('ExploreState shows feed errors only when nothing loaded', () {
      final state = ExploreState.from(
        city: _city('mumbai'),
        filters: const ExploreFilterSelection(),
        query: '',
        feed: CatchAsyncState.error(StateError('feed down')),
        organizers: const CatchAsyncState.loading(),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: null,
      );
      expect(state.status, ExploreStatus.error);
      expect(state.retryTarget, ExploreRetryTarget.feed);
    });

    test('ExploreState follows organisers only with a format they list', () {
      final runOrganizer = buildOrganizer(id: 'run-club');
      final quizOrganizer = buildOrganizer(id: 'quiz-club');
      final state = ExploreState.from(
        city: _city('mumbai'),
        filters: const ExploreFilterSelection(format: CatchFormat.run),
        query: '',
        feed: CatchAsyncState.data(
          ExploreFeedViewModel(
            items: [
              _exploreItem(
                id: 'run',
                organizer: runOrganizer,
                startTime: DateTime(2026, 7, 2, 7),
              ),
            ],
          ),
        ),
        organizers: CatchAsyncState.data(
          ExploreViewModel(
            joinedOrganizers: const [],
            allOrganizers: [runOrganizer, quizOrganizer],
          ),
        ),
        now: DateTime(2026, 7, 1, 12),
        authResolved: true,
        uid: 'runner-1',
      );
      expect(state.organizers.map((entry) => entry.organizer.id), ['run-club']);
      expect(
        state.organizers.single.follow,
        ExploreOrganizerMembershipActionState.follow,
      );
    });

    test(
      'ExploreCityPickerState exposes provider-free picker availability',
      () {
        final ready = ExploreCityPickerState.from(
          selectedCity: _city('mumbai'),
          cities: [_city('mumbai'), _city('delhi')],
          cityListLoading: false,
          cityListError: null,
        );
        expect(ready.enabled, isTrue);
        expect(ready.cities, hasLength(2));

        final loading = ExploreCityPickerState.from(
          selectedCity: _city('mumbai'),
          cities: const [],
          cityListLoading: true,
          cityListError: null,
        );
        expect(loading.enabled, isFalse);

        final failed = ExploreCityPickerState.from(
          selectedCity: _city('mumbai'),
          cities: [_city('mumbai')],
          cityListLoading: false,
          cityListError: StateError('offline'),
        );
        expect(failed.enabled, isFalse);
      },
    );

    test('exploreShowsAccountControls waits for a signed-in session', () {
      expect(exploreShowsAccountControls(authResolved: false, uid: 'u'), false);
      expect(exploreShowsAccountControls(authResolved: true, uid: null), false);
      expect(exploreShowsAccountControls(authResolved: true, uid: 'u'), true);
    });

    test('map view model preserves external event identity and coordinate', () {
      final external = _externalEvent(
        id: 'external-map-event',
        title: 'Bandra Mixer',
        citySlug: 'mumbai',
        startTime: DateTime(2026, 7, 18, 19),
      );

      final mapViewModel = exploreMapViewModelFromFeed(
        ExploreFeedViewModel(
          items: const [],
          externalItems: [ExploreExternalEventItem(event: external)],
        ),
      );

      expect(mapViewModel.externalPinnedItems, hasLength(1));
      expect(
        mapViewModel.externalPinnedItems.single.mapId,
        'external:external-map-event',
      );
      expect(
        mapViewModel.externalPinnedItems.single.coordinate,
        const LocationCoordinate(19.0435, 72.8204),
      );
    });

    test(
      'selectedExploreCityProvider defaults to Mumbai and clears search on change',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        expect(container.read(selectedExploreCityProvider), _city('mumbai'));

        container.read(exploreSearchQueryProvider.notifier).setQuery('stride');
        container
            .read(selectedExploreCityProvider.notifier)
            .setCity(_city('delhi'));

        expect(container.read(selectedExploreCityProvider), _city('delhi'));
        expect(container.read(exploreSearchQueryProvider), isEmpty);
        expect(
          container.read(selectedExploreCityWasUserSelectedProvider),
          true,
        );
      },
    );

    test('autoSelectCity sets city when user has not made a manual pick', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(selectedExploreCityProvider), _city('mumbai'));

      container
          .read(selectedExploreCityProvider.notifier)
          .autoSelectCity(_city('delhi'));

      expect(container.read(selectedExploreCityProvider), _city('delhi'));
      expect(container.read(selectedExploreCityWasUserSelectedProvider), false);
    });

    test('autoSelectCity does not override a manual city choice', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container
          .read(selectedExploreCityProvider.notifier)
          .setCity(_city('bangalore'));
      expect(container.read(selectedExploreCityProvider), _city('bangalore'));

      container
          .read(selectedExploreCityProvider.notifier)
          .autoSelectCity(_city('mumbai'));
      expect(container.read(selectedExploreCityProvider), _city('bangalore'));
    });

    test('setCity clears search query while autoSelectCity also clears it', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(exploreSearchQueryProvider.notifier).setQuery('stride');
      container
          .read(selectedExploreCityProvider.notifier)
          .autoSelectCity(_city('delhi'));

      expect(container.read(exploreSearchQueryProvider), isEmpty);
    });

    test(
      'matchesExploreOrganizerSearchQuery matches name, area, host, and tags',
      () {
        final bandraOrganizer = buildOrganizer();
        final hostOrganizer = buildOrganizer(
          id: 'club-2',
          name: 'Sunrise Crew',
          hostName: 'Asha',
        );
        final taggedOrganizer = buildOrganizer(
          id: 'club-3',
          name: 'Night Pacers',
          tags: const ['tempo', 'community'],
        );

        expect(
          matchesExploreOrganizerSearchQuery(bandraOrganizer, 'bandra'),
          isTrue,
        );
        expect(
          matchesExploreOrganizerSearchQuery(hostOrganizer, 'asha'),
          isTrue,
        );
        expect(
          matchesExploreOrganizerSearchQuery(taggedOrganizer, 'tempo'),
          isTrue,
        );
        expect(
          matchesExploreOrganizerSearchQuery(taggedOrganizer, 'missing'),
          isFalse,
        );
      },
    );

    test('debouncedExploreSearchQuery debounces and trims the server key', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(exploreSearchQueryProvider.notifier).setQuery('asha ');

      // Keep the autoDispose provider mounted while it debounces, the way the
      // view models do by watching it (otherwise the pending timer is disposed).
      final subscription = container.listen(
        debouncedExploreSearchQueryProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      // The live query is available immediately, but the debounced server key
      // lags until the typing pause elapses — so a keystroke can't fire a call.
      expect(container.read(exploreSearchQueryProvider), 'asha ');
      expect(subscription.read().isLoading, isTrue);

      // After the debounce window it settles to the trimmed query, so a trailing
      // space no longer mints a distinct search key.
      expect(
        await container.read(debouncedExploreSearchQueryProvider.future),
        'asha',
      );
    });

    test(
      'debouncedExploreSearchQuery settles immediately for short queries',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        container.read(exploreSearchQueryProvider.notifier).setQuery('a');

        final subscription = container.listen(
          debouncedExploreSearchQueryProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        // Clears and single characters bypass the debounce: nothing to search.
        expect(
          await container.read(debouncedExploreSearchQueryProvider.future),
          'a',
        );
      },
    );

    test(
      'exploreOrganizersViewModelProvider partitions joined and discover clubs',
      () async {
        final memberOrganizer = buildOrganizer(id: 'member-club');
        final followedOrganizer = buildOrganizer(
          id: 'followed-club',
          hostUserId: 'host-2',
        );
        final discoverOrganizer = buildOrganizer(
          id: 'discover-club',
          hostUserId: 'host-3',
        );
        final hostedOrganizer = buildOrganizer(
          id: 'hosted-club',
          hostUserId: 'runner-1',
        );

        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-1')),
            watchActiveOrganizerFollowsForUserProvider('runner-1').overrideWith(
              (ref) => Stream.value([
                _membership(organizerId: 'member-club'),
                _membership(organizerId: 'followed-club'),
              ]),
            ),
            watchOrganizersByLocationProvider(_mumbaiMarketId).overrideWith(
              (ref) => Stream.value([
                memberOrganizer,
                followedOrganizer,
                discoverOrganizer,
                hostedOrganizer,
              ]),
            ),
          ],
        );
        addTearDown(container.dispose);

        final subscription = container.listen(
          exploreOrganizersViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        await flushTestEventQueue();

        expect(
          subscription.read().hasValue,
          isTrue,
          reason: '${subscription.read()}',
        );
        final viewModel = subscription.read().value!;

        expect(viewModel.joinedOrganizers.map((organizer) => organizer.id), [
          'member-club',
          'followed-club',
        ]);
        expect(viewModel.allOrganizers.map((organizer) => organizer.id), [
          'member-club',
          'followed-club',
          'discover-club',
          'hosted-club',
        ]);
        expect(viewModel.joinedOrganizerIds, {'member-club', 'followed-club'});
      },
    );

    test(
      'exploreOrganizersViewModelProvider shows empty city without waiting for auth',
      () async {
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => const Stream.empty()),
            watchOrganizersByLocationProvider(
              _mumbaiMarketId,
            ).overrideWith((ref) => Stream.value(const <Organizer>[])),
          ],
        );
        addTearDown(container.dispose);

        final subscription = container.listen(
          exploreOrganizersViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.pump();
        await flushTestEventQueue();
        await container.pump();

        final viewModel = subscription.read().value!;

        expect(viewModel.joinedOrganizers, isEmpty);
        expect(viewModel.allOrganizers, isEmpty);
      },
    );

    test(
      'filteredExploreOrganizersProvider applies the normalized search query',
      () async {
        final bandraOrganizer = buildOrganizer(id: 'bandra-club');
        final ashaOrganizer = buildOrganizer(
          id: 'asha-club',
          hostName: 'Asha',
          area: 'Juhu',
        );
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value(null)),
            exploreSearchRepositoryProvider.overrideWithValue(
              _FakeExploreSearchRepository(error: StateError('search offline')),
            ),
            watchOrganizersByLocationProvider(_mumbaiMarketId).overrideWith(
              (ref) => Stream.value([bandraOrganizer, ashaOrganizer]),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(exploreSearchQueryProvider.notifier).setQuery('  asha');

        final subscription = container.listen(
          filteredExploreOrganizersProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.pump();

        expect(subscription.read().value, [ashaOrganizer]);
      },
    );

    test(
      'exploreFeedViewModelProvider keeps external supply separate',
      () async {
        final externalEvent = _externalEvent(
          id: 'external-mumbai-mixer',
          title: 'Mumbai Singles Mixer',
          citySlug: 'mumbai',
          startTime: DateTime.now().add(const Duration(days: 1)),
        );
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value(null)),
            watchOrganizersByLocationProvider(
              _mumbaiMarketId,
            ).overrideWith((ref) => Stream.value(const <Organizer>[])),
            eventDiscoveryRepositoryProvider.overrideWithValue(
              _FakeEventDiscoveryRepository([]),
            ),
            externalEventRepositoryProvider.overrideWithValue(
              _FakeExternalEventRepository([externalEvent]),
            ),
          ],
        );
        addTearDown(container.dispose);
        container
            .read(exploreFiltersProvider.notifier)
            .setTimeFilter(ExploreTimeFilter.thisWeek);

        final subscription = container.listen(
          exploreFeedViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.pump();
        await flushTestEventQueue();
        await container.pump();

        expect(
          subscription.read().hasValue,
          isTrue,
          reason: '${subscription.read()}',
        );
        final viewModel = subscription.read().value!;

        expect(viewModel.items, isEmpty);
        expect(viewModel.externalItems.map((item) => item.event.id), [
          'external-mumbai-mixer',
        ]);
        expect(viewModel.count, 1);
      },
    );

    test('a search finds an event past the days shown', () async {
      final organizer = buildOrganizer(id: 'later-club');
      final later = buildEvent(
        id: 'later-event',
        organizerId: organizer.id,
        startTime: DateTime.now().add(const Duration(days: 20)),
      );
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(null)),
          eventDiscoveryRepositoryProvider.overrideWithValue(
            _FakeEventDiscoveryRepository([]),
          ),
          externalEventRepositoryProvider.overrideWithValue(
            _FakeExternalEventRepository([]),
          ),
          exploreSearchRepositoryProvider.overrideWithValue(
            _FakeExploreSearchRepository(
              result: ExploreSearchResult(
                eventIds: [later.id],
                organizerIds: const [],
              ),
            ),
          ),
          debouncedExploreSearchQueryProvider.overrideWith(
            (ref) async => 'quiz',
          ),
          watchExploreSearchEventsProvider(
            ExploreSearchEventsQuery([later.id]),
          ).overrideWith((ref) => Stream.value([later])),
        ],
      );
      addTearDown(container.dispose);
      container.read(exploreSearchQueryProvider.notifier).setQuery('quiz');
      final subscription = container.listen(
        exploreFeedViewModelProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);
      for (var turn = 0; turn < 3; turn++) {
        await flushTestEventQueue();
        await container.pump();
      }

      expect(subscription.read().value?.items.map((item) => item.event.id), [
        later.id,
      ]);
    });

    test(
      'exploreFeedViewModelProvider resolves viewer-specific availability',
      () async {
        final user = event_test.buildUser();
        final organizer = buildOrganizer(id: 'club-availability');
        final joinedEvent = event_test.buildEvent(
          id: 'joined-event',
          organizerId: organizer.id,
          startTime: DateTime.now().add(const Duration(days: 1)),
        );
        final savedEvent = event_test.buildEvent(
          id: 'saved-event',
          organizerId: organizer.id,
          startTime: DateTime.now().add(const Duration(days: 2)),
        );
        final requestEvent = event_test.buildEvent(
          id: 'request-event',
          organizerId: organizer.id,
          startTime: DateTime.now().add(const Duration(days: 3)),
          eventPolicy: EventPolicyBundle.requestToJoinEvent(
            capacityLimit: 12,
            basePriceInPaise: 0,
          ),
        );
        final savedEdge = SavedEvent(
          id: savedEventId(uid: user.uid, eventId: savedEvent.id),
          uid: user.uid,
          eventId: savedEvent.id,
          savedAt: DateTime(2026, 5, 26),
        );

        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value(user.uid)),
            watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
            watchOrganizersByLocationProvider(
              _mumbaiMarketId,
            ).overrideWith((ref) => Stream.value([organizer])),
            watchActiveOrganizerFollowsForUserProvider(
              user.uid,
            ).overrideWith((ref) => Stream.value(const <OrganizerFollow>[])),
            watchEventParticipationsForUserProvider(user.uid).overrideWith(
              (ref) => Stream.value([
                event_test.buildEventParticipation(
                  event: joinedEvent,
                  uid: user.uid,
                ),
              ]),
            ),
            watchSignedUpEventCardsProvider(user.uid).overrideWith(
              (ref) => Stream.value(guestEventCardsOf([joinedEvent])),
            ),
            watchSavedEventsForUserProvider(
              user.uid,
            ).overrideWith((ref) => Stream.value([savedEdge])),
            watchSavedEventCardsProvider(user.uid).overrideWith(
              (ref) => Stream.value(guestEventCardsOf([savedEvent])),
            ),
            eventDiscoveryRepositoryProvider.overrideWithValue(
              _FakeEventDiscoveryRepository(
                eventsCarrying(organizer, [
                  joinedEvent,
                  requestEvent,
                  savedEvent,
                ]),
              ),
            ),
            externalEventRepositoryProvider.overrideWithValue(
              _FakeExternalEventRepository([]),
            ),
          ],
        );
        addTearDown(container.dispose);
        container
            .read(exploreFiltersProvider.notifier)
            .setTimeFilter(ExploreTimeFilter.thisWeek);

        final subscription = container.listen(
          exploreFeedViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.pump();
        await flushTestEventQueue();
        await container.pump();

        expect(
          subscription.read().hasValue,
          isTrue,
          reason: '${subscription.read()}',
        );
        final byId = {
          for (final item in subscription.read().value!.items)
            item.event.id: item,
        };

        expect(byId['joined-event']?.status, EventTileStatus.joined);
        expect(byId['saved-event']?.status, EventTileStatus.saved);
        expect(
          byId['request-event']?.availability?.status,
          ViewerEventAvailabilityStatus.requestRequired,
        );
      },
    );

    test('exploreFeedViewModelProvider shows booked and saved events only when '
        'discovery returns them', () async {
      final user = event_test.buildUser(uid: 'runner-own-events');
      final organizer = buildOrganizer(id: 'club-own-events');
      final joinedEvent = event_test.buildEvent(
        id: 'joined-elsewhere',
        organizerId: organizer.id,
        startTime: DateTime.now().add(const Duration(days: 1)),
      );
      final savedEvent = event_test.buildEvent(
        id: 'saved-elsewhere',
        organizerId: organizer.id,
        startTime: DateTime.now().add(const Duration(days: 2)),
      );
      final discoverableEvent = event_test.buildEvent(
        id: 'discoverable-own-events',
        organizerId: organizer.id,
        startTime: DateTime.now().add(const Duration(days: 3)),
      );

      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(user.uid)),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
          watchOrganizersByLocationProvider(
            _mumbaiMarketId,
          ).overrideWith((ref) => Stream.value([organizer])),
          watchActiveOrganizerFollowsForUserProvider(
            user.uid,
          ).overrideWith((ref) => Stream.value(const <OrganizerFollow>[])),
          watchEventParticipationsForUserProvider(user.uid).overrideWith(
            (ref) => Stream.value([
              event_test.buildEventParticipation(
                event: joinedEvent,
                uid: user.uid,
              ),
            ]),
          ),
          watchSavedEventsForUserProvider(user.uid).overrideWith(
            (ref) => Stream.value([
              SavedEvent(
                id: savedEventId(uid: user.uid, eventId: savedEvent.id),
                uid: user.uid,
                eventId: savedEvent.id,
                savedAt: DateTime(2026, 5, 26),
              ),
            ]),
          ),
          eventDiscoveryRepositoryProvider.overrideWithValue(
            _FakeEventDiscoveryRepository(
              eventsCarrying(organizer, [discoverableEvent]),
            ),
          ),
          externalEventRepositoryProvider.overrideWithValue(
            _FakeExternalEventRepository([]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container
          .read(exploreFiltersProvider.notifier)
          .setTimeFilter(ExploreTimeFilter.thisWeek);

      final subscription = container.listen(
        exploreFeedViewModelProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);
      await container.pump();
      await flushTestEventQueue();
      await container.pump();

      expect(subscription.read().hasValue, isTrue);
      final viewModel = subscription.read().value!;
      expect(viewModel.items.map((item) => item.event.id), [
        'discoverable-own-events',
      ]);
    });

    test(
      'exploreFeedViewModelProvider adds live search hits discovery missed',
      () async {
        final organizer = buildOrganizer(id: 'club-search');
        final discoverableEvent = event_test.buildEvent(
          id: 'discoverable-search',
          organizerId: organizer.id,
          startTime: DateTime.now().add(const Duration(days: 1)),
        );
        final hitEvent = event_test.buildEvent(
          id: 'search-hit',
          organizerId: organizer.id,
          startTime: DateTime.now().add(const Duration(days: 3)),
        );

        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value(null)),
            watchOrganizersByLocationProvider(
              _mumbaiMarketId,
            ).overrideWith((ref) => Stream.value([organizer])),
            exploreSearchRepositoryProvider.overrideWithValue(
              const _FakeExploreSearchRepository(
                result: ExploreSearchResult(
                  organizerIds: [],
                  eventIds: ['search-hit'],
                ),
              ),
            ),
            watchExploreSearchEventsProvider(
              ExploreSearchEventsQuery(const ['search-hit']),
            ).overrideWith(
              (ref) => Stream.value(eventsCarrying(organizer, [hitEvent])),
            ),
            eventDiscoveryRepositoryProvider.overrideWithValue(
              _FakeEventDiscoveryRepository(
                eventsCarrying(organizer, [discoverableEvent]),
              ),
            ),
            externalEventRepositoryProvider.overrideWithValue(
              _FakeExternalEventRepository([]),
            ),
          ],
        );
        addTearDown(container.dispose);
        container
            .read(exploreFiltersProvider.notifier)
            .setTimeFilter(ExploreTimeFilter.thisWeek);
        container.read(exploreSearchQueryProvider.notifier).setQuery('sunrise');

        final subscription = container.listen(
          exploreFeedViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.read(debouncedExploreSearchQueryProvider.future);
        await container.pump();
        await flushTestEventQueue();
        await container.pump();

        expect(
          subscription.read().hasValue,
          isTrue,
          reason: '${subscription.read()}',
        );
        expect(subscription.read().value!.items.map((item) => item.event.id), [
          'search-hit',
        ]);
      },
    );

    test(
      'exploreOrganizersViewModelProvider surfaces auth uid errors',
      () async {
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith(
              (ref) => Stream.error(StateError('uid failed')),
            ),
            filteredExploreOrganizersProvider.overrideWithValue(
              AsyncData([buildOrganizer(id: 'available-club')]),
            ),
          ],
        );
        addTearDown(container.dispose);

        final subscription = container.listen(
          exploreOrganizersViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.pump();

        expect(subscription.read().hasError, isTrue);
        expect(subscription.read().error, isA<StateError>());
      },
    );

    test(
      'exploreOrganizersViewModelProvider surfaces filtered list errors',
      () async {
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-1')),
            filteredExploreOrganizersProvider.overrideWithValue(
              AsyncError(StateError('filter failed'), StackTrace.empty),
            ),
          ],
        );
        addTearDown(container.dispose);

        final subscription = container.listen(
          exploreOrganizersViewModelProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        await container.pump();

        expect(subscription.read().hasError, isTrue);
        expect(subscription.read().error, isA<StateError>());
      },
    );
  });
}

class _FakeEventDiscoveryRepository extends Fake
    implements EventDiscoveryRepository {
  _FakeEventDiscoveryRepository(this.events);

  final List<Event> events;

  @override
  Future<List<Event>> fetchDiscoverableEvents(EventDiscoveryQuery query) async {
    return events;
  }

  @override
  Future<CursorPage<Event, PageCursor<Event>>> fetchDiscoverableEventsPage(
    EventDiscoveryQuery query, {
    PageCursor<Event>? startAfter,
  }) async => CursorPage(items: events, hasMore: false);
}

class _FakeExternalEventRepository extends Fake
    implements ExternalEventRepository {
  _FakeExternalEventRepository(this.events);

  final List<ExternalEvent> events;

  @override
  Future<CursorPage<ExternalEvent, PageCursor<ExternalEvent>>>
  fetchDiscoverableExternalEventsPage(
    ExternalEventDiscoveryQuery query, {
    PageCursor<ExternalEvent>? startAfter,
  }) async => CursorPage(items: events, hasMore: false);
}

ExternalEvent _externalEvent({
  required String id,
  required String title,
  required String citySlug,
  required DateTime startTime,
  List<ExternalEventLink> externalLinks = const [
    ExternalEventLink(
      platform: 'luma',
      url: 'https://luma.com/e',
      linkType: 'booking_or_event_page',
      sourceEventKey: 'external-source-key',
      candidateId: 'candidate-external',
      primary: true,
    ),
  ],
}) {
  return ExternalEvent(
    id: id,
    canonicalHostId: 'host-moonmoth',
    compatibilityOrganizerId: 'club-moonmoth',
    title: title,
    description: 'A reviewed external event.',
    startTime: startTime,
    endTime: startTime.add(const Duration(hours: 2)),
    meetingPoint: 'Bandra Amphitheatre',
    latitude: 19.0435,
    longitude: 72.8204,
    activityKind: ActivityKind.singlesMixer,
    interactionModel: EventInteractionModel.freeFormMixer,
    status: 'active',
    publicationStatus: 'public',
    citySlug: citySlug,
    externalLinks: externalLinks,
  );
}

class _FakeExploreSearchRepository implements ExploreSearchRepository {
  const _FakeExploreSearchRepository({
    this.error,
    this.result = ExploreSearchResult.empty,
  });

  final Object? error;
  final ExploreSearchResult result;

  @override
  Future<ExploreSearchResult> searchExplore({
    required String query,
    required String cityName,
    int limit = 20,
  }) async {
    final error = this.error;
    if (error != null) throw error;
    return result;
  }
}
