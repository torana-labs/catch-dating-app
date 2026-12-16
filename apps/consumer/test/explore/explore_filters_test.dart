// size-exemption: pre-existing; split before it grows further.
import 'dart:async';

import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_map_screen.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/discovery/data/event_discovery_repository.dart';
import 'package:catch_dating_app/contexts/events/data/external_event_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/external_event.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/explore/presentation/explore_filter_logic.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:catch_platform/l10n/distance_formatter.dart';
import 'package:catch_test_support/event_organizer_summary_fixture.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_test;
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'explore_device_location_fakes.dart';

final _l10n = AppLocalizationsEn();

CityData _city(String name) => cityOptionByName(name)!.toCityData();

String get _mumbaiMarketId => _city('mumbai').effectiveMarketId;

void main() {
  group('Explore filters', () {
    test('ExploreFilterRailState derives active count and semantics', () {
      final empty = ExploreFilterRailState.from(
        const ExploreFilterSelection(),
        l10n: _l10n,
      );
      expect(empty.activeCount, 0);
      expect(empty.filterButtonSemanticLabel, 'Open explore filters');

      final active = ExploreFilterRailState.from(
        const ExploreFilterSelection(
          distanceFilter: ExploreDistanceFilter.threeKm,
          highRatedOnly: true,
          joinedOnly: true,
          activityTag: 'dinner',
          area: 'Bandra',
        ),
        l10n: _l10n,
      );
      expect(active.activeCount, 5);
      expect(
        active.filterButtonSemanticLabel,
        'Open explore filters, 5 active',
      );
    });

    test('ExploreFilterSheetState derives distance and area options', () {
      final sheetState = ExploreFilterSheetState.from(
        filters: const ExploreFilterSelection(area: 'Bandra'),
        sourceOrganizers: [
          buildOrganizer(id: 'area-khar', area: 'Khar'),
          buildOrganizer(id: 'area-empty', area: ''),
        ],
        l10n: _l10n,
      );

      expect(sheetState.distanceOptions.map((option) => option.label), [
        'Any',
        '1 km',
        '3 km',
        '5 km',
        '10 km',
      ]);
      expect(sheetState.areaOptions, ['Bandra', 'Khar']);
      expect(sheetState.activeCount, 1);
      expect(sheetState.actionLabel, 'Show 0 plans');
      expect(sheetState.actionLoading, isFalse);
    });

    test('ExploreFilterSheetState keeps cursor counts honest', () {
      final state = ExploreFilterSheetState.from(
        filters: const ExploreFilterSelection(),
        sourceOrganizers: const [],
        viewModel: const ExploreFeedViewModel(items: [], isExhaustive: false),
        l10n: _l10n,
      );

      expect(state.actionLabel, 'Show 0+ plans');
      expect(state.actionLoading, isFalse);

      final loading = state.withLiveResults(
        filters: const ExploreFilterSelection(highRatedOnly: true),
        viewModel: null,
        feedLoading: true,
        l10n: _l10n,
      );
      expect(loading.actionLabel, 'Updating plans');
      expect(loading.actionLoading, isTrue);
      expect(loading.activeCount, 1);
    });

    test('setCity clears city-local filters but keeps global filters', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final filters = container.read(exploreFiltersProvider.notifier);
      filters.toggleThisWeekOnly();
      filters.toggleHighRatedOnly();
      filters.toggleDistanceFilter(ExploreDistanceFilter.threeKm);
      filters.toggleActivityTag('tempo');
      filters.toggleArea('Bandra');

      container
          .read(selectedExploreCityProvider.notifier)
          .setCity(_city('delhi'));

      final selection = container.read(exploreFiltersProvider);
      expect(selection.timeFilter, ExploreTimeFilter.thisWeek);
      expect(selection.thisWeekOnly, isTrue);
      expect(selection.distanceFilter, ExploreDistanceFilter.any);
      expect(selection.highRatedOnly, isTrue);
      expect(selection.activityTag, isNull);
      expect(selection.area, isNull);
    });

    test('distance filter values define proximity radii', () {
      expect(exploreDistanceFilterKm(ExploreDistanceFilter.any), isNull);
      expect(exploreDistanceFilterKm(ExploreDistanceFilter.oneKm), 1);
      expect(exploreDistanceFilterKm(ExploreDistanceFilter.threeKm), 3);
      expect(exploreDistanceFilterKm(ExploreDistanceFilter.fiveKm), 5);
      expect(exploreDistanceFilterKm(ExploreDistanceFilter.tenKm), 10);
    });

    test('distance filter requires a resolved device location', () async {
      final container = ProviderContainer(
        overrides: [
          deviceLocationProvider.overrideWith(() => _FakeDeviceLocation(null)),
        ],
      );
      addTearDown(container.dispose);

      final failure = await container
          .read(exploreFiltersProvider.notifier)
          .applyDistanceFilter(ExploreDistanceFilter.threeKm);

      expect(failure, DeviceLocationFailure.unavailable);
      expect(
        container.read(exploreFiltersProvider).distanceFilter,
        ExploreDistanceFilter.any,
      );
    });

    test('distance filter applies after device location resolves', () async {
      final container = ProviderContainer(
        overrides: [
          deviceLocationProvider.overrideWith(
            () =>
                _FakeDeviceLocation(const LocationCoordinate(19.0608, 72.8365)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final failure = await container
          .read(exploreFiltersProvider.notifier)
          .applyDistanceFilter(ExploreDistanceFilter.threeKm);

      expect(failure, isNull);
      expect(
        container.read(exploreFiltersProvider).distanceFilter,
        ExploreDistanceFilter.threeKm,
      );
    });

    test('empty map recovery widens only bounded radius filters', () {
      expect(
        widerExploreMapDistanceFilter(ExploreDistanceFilter.oneKm),
        ExploreDistanceFilter.threeKm,
      );
      expect(
        widerExploreMapDistanceFilter(ExploreDistanceFilter.threeKm),
        ExploreDistanceFilter.fiveKm,
      );
      expect(
        widerExploreMapDistanceFilter(ExploreDistanceFilter.fiveKm),
        ExploreDistanceFilter.tenKm,
      );
      expect(
        widerExploreMapDistanceFilter(ExploreDistanceFilter.tenKm),
        isNull,
      );
      expect(widerExploreMapDistanceFilter(ExploreDistanceFilter.any), isNull);
    });

    test('applyExploreFilters combines quick filters', () {
      final now = DateTime(2026, 1, 1, 8);
      final matchingOrganizer = buildOrganizer(
        id: 'matching-club',
        tags: const ['tempo'],
        rating: 4.8,
        nextEventAt: now.add(const Duration(days: 2)),
      );
      final staleEventOrganizer = buildOrganizer(
        id: 'stale-event-club',
        tags: const ['tempo'],
        rating: 4.9,
        nextEventAt: now.subtract(const Duration(hours: 1)),
      );
      final lowRatedOrganizer = buildOrganizer(
        id: 'low-rated-club',
        tags: const ['tempo'],
        rating: 4.2,
        nextEventAt: now.add(const Duration(days: 2)),
      );
      final wrongAreaOrganizer = buildOrganizer(
        id: 'wrong-area-club',
        area: 'Juhu',
        tags: const ['tempo'],
        rating: 4.8,
        nextEventAt: now.add(const Duration(days: 2)),
      );

      final filtered = applyExploreFilters(
        organizers: [
          matchingOrganizer,
          staleEventOrganizer,
          lowRatedOrganizer,
          wrongAreaOrganizer,
        ],
        filters: const ExploreFilterSelection(
          highRatedOnly: true,
          joinedOnly: true,
          activityTag: 'Tempo',
          area: 'bandra',
        ),
        joinedOrganizerIds: {
          'matching-club',
          'stale-event-club',
          'wrong-area-club',
        },
        now: now,
      );

      expect(filtered.map((organizer) => organizer.id), ['matching-club']);
    });

    test('applyExploreFilters uses the selected time window', () {
      final now = DateTime(2026, 5, 26, 10);
      final tonightOrganizer = buildOrganizer(
        id: 'tonight-club',
        nextEventAt: DateTime(2026, 5, 26, 19),
      );
      final tomorrowOrganizer = buildOrganizer(
        id: 'tomorrow-club',
        nextEventAt: DateTime(2026, 5, 27, 8),
      );
      final weekendOrganizer = buildOrganizer(
        id: 'weekend-club',
        nextEventAt: DateTime(2026, 5, 30, 8),
      );

      final filtered = applyExploreFilters(
        organizers: [tonightOrganizer, tomorrowOrganizer, weekendOrganizer],
        filters: const ExploreFilterSelection(
          timeFilter: ExploreTimeFilter.tonight,
        ),
        joinedOrganizerIds: const {},
        now: now,
      );

      expect(filtered.map((organizer) => organizer.id), ['tonight-club']);
    });

    test('applyExploreFilters ignores a distance-only selection on clubs', () {
      final now = DateTime(2026, 1, 1, 8);
      // Well outside the default "this week" window: if a distance-only
      // selection wrongly triggered club time-filtering, this club would vanish.
      final organizer = buildOrganizer(
        id: 'club-distance-only',
        nextEventAt: now.add(const Duration(days: 30)),
      );
      const filters = ExploreFilterSelection(
        distanceFilter: ExploreDistanceFilter.fiveKm,
      );

      // Distance is an active filter globally (it narrows the events feed)...
      expect(filters.hasActiveFilters, isTrue);
      // ...but not for the club list, which has no coordinates to filter on.
      expect(filters.hasActiveOrganizerFilters, isFalse);

      final filtered = applyExploreFilters(
        organizers: [organizer],
        filters: filters,
        joinedOrganizerIds: const {},
        now: now,
      );

      expect(filtered.map((organizer) => organizer.id), ['club-distance-only']);
    });

    test(
      'organizerMatchesScopeFilters short-circuits the tag check for events',
      () {
        // Default tags are ['social'] — the club does not carry 'running'.
        final organizer = buildOrganizer(id: 'club-social');
        const filters = ExploreFilterSelection(activityTag: 'running');

        // The events query already filtered by ActivityKind, so the club need not
        // also carry the tag as free text.
        expect(
          organizerMatchesScopeFilters(
            organizer: organizer,
            filters: filters,
            joinedOrganizerIds: const {},
            activityHandledByEventFilter: true,
          ),
          isTrue,
        );
        // The club list has no event filter behind it, so the tag must match.
        expect(
          organizerMatchesScopeFilters(
            organizer: organizer,
            filters: filters,
            joinedOrganizerIds: const {},
          ),
          isFalse,
        );
      },
    );

    test(
      'exploreFeedViewModelProvider filters events by device distance',
      () async {
        final organizer = buildOrganizer(id: 'club-distance');
        final near = event_test.buildEvent(
          id: 'near-event',
          organizerId: organizer.id,
          meetingPoint: 'Near plaza',
          startTime: DateTime.now().add(const Duration(days: 1)),
          startingPointLat: 19.0,
          startingPointLng: 72.01,
        );
        final far = event_test.buildEvent(
          id: 'far-event',
          organizerId: organizer.id,
          meetingPoint: 'Far park',
          startTime: DateTime.now().add(const Duration(days: 2)),
          startingPointLat: 19.0,
          startingPointLng: 72.09,
        );
        final container = ProviderContainer(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value(null)),
            watchOrganizersByLocationProvider(
              _mumbaiMarketId,
            ).overrideWith((ref) => Stream.value([organizer])),
            eventDiscoveryRepositoryProvider.overrideWithValue(
              _FakeEventDiscoveryRepository(
                eventsCarrying(organizer, [far, near]),
              ),
            ),
            externalEventRepositoryProvider.overrideWithValue(
              _FakeExternalEventRepository([]),
            ),
            deviceLocationProvider.overrideWith(
              () => _FakeDeviceLocation(const LocationCoordinate(19.0, 72.0)),
            ),
          ],
        );
        addTearDown(container.dispose);
        container
            .read(exploreFiltersProvider.notifier)
            .setTimeFilter(ExploreTimeFilter.thisWeek);
        container
            .read(exploreFiltersProvider.notifier)
            .setDistanceFilter(ExploreDistanceFilter.threeKm);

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

        expect(viewModel.items.map((item) => item.event.id), ['near-event']);
        expect(viewModel.items.single.distanceFromUserKm, lessThan(3));
        expect(
          DistanceFormatter.away(
            _l10n,
            viewModel.items.single.distanceFromUserKm,
          ),
          contains('km away'),
        );
      },
    );
  });
}

class _FakeDeviceLocation extends FakeDeviceLocation {
  _FakeDeviceLocation(super.location);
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
  Future<List<ExternalEvent>> fetchDiscoverableExternalEvents(
    ExternalEventDiscoveryQuery query,
  ) async {
    return events;
  }

  @override
  Future<CursorPage<ExternalEvent, PageCursor<ExternalEvent>>>
  fetchDiscoverableExternalEventsPage(
    ExternalEventDiscoveryQuery query, {
    PageCursor<ExternalEvent>? startAfter,
  }) async => CursorPage(items: events, hasMore: false);
}
