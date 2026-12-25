import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_consumer_app/explore/explore_filter_logic.dart';
import 'package:catch_discovery/data/explore_search_repository.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_kernel/sentinels.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/cache/cache_time_bucket.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'explore_view_model.freezed.dart';
part 'explore_view_model.g.dart';

/// The stretch of time Explore lists: tonight, the coming seven days or the
/// seven after them. Compact windows show the week as Tonight, This weekend
/// and Coming up; expanded windows offer all three as chips.
enum ExploreTimeFilter { tonight, thisWeek, nextWeek }

/// Explore opens on the coming week.
const ExploreTimeFilter defaultExploreTimeFilter = ExploreTimeFilter.thisWeek;

enum ExploreDistanceFilter { any, oneKm, threeKm, fiveKm, tenKm }

double? exploreDistanceFilterKm(ExploreDistanceFilter filter) {
  return switch (filter) {
    ExploreDistanceFilter.any => null,
    ExploreDistanceFilter.oneKm => 1,
    ExploreDistanceFilter.threeKm => 3,
    ExploreDistanceFilter.fiveKm => 5,
    ExploreDistanceFilter.tenKm => 10,
  };
}

class ExploreTimeWindow {
  const ExploreTimeWindow({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  bool contains(DateTime value) {
    return !value.isBefore(start) && value.isBefore(end);
  }
}

/// Tonight runs from six in the evening to three the next morning, so a late
/// night stays tonight's; the weeks are seven days from now and the seven
/// after them.
ExploreTimeWindow exploreTimeWindowFor(ExploreTimeFilter filter, DateTime now) {
  switch (filter) {
    case ExploreTimeFilter.tonight:
      final today = _startOfDay(now);
      final baseDay = now.hour < 3
          ? today.subtract(const Duration(days: 1))
          : today;
      return ExploreTimeWindow(
        start: baseDay.add(const Duration(hours: 18)),
        end: baseDay.add(const Duration(days: 1, hours: 3)),
      );
    case ExploreTimeFilter.thisWeek:
      return ExploreTimeWindow(
        start: now,
        end: now.add(const Duration(days: 7)),
      );
    case ExploreTimeFilter.nextWeek:
      final start = now.add(const Duration(days: 7));
      return ExploreTimeWindow(
        start: start,
        end: start.add(const Duration(days: 7)),
      );
  }
}

/// The window Explore reads for [filter]. Tonight falls inside the coming
/// week, so both read the same window and switching between them filters
/// what is already loaded.
///
/// It moves by whole hours and covers the shown window: a refresh within the
/// hour asks for the same list again, so the events on screen stay while it
/// loads.
ExploreTimeWindow exploreQueryWindowFor(
  ExploreTimeFilter filter,
  DateTime now,
) {
  final window = exploreTimeWindowFor(
    filter == ExploreTimeFilter.nextWeek
        ? ExploreTimeFilter.nextWeek
        : ExploreTimeFilter.thisWeek,
    CacheTimeBucket.hour(now).start,
  );
  return ExploreTimeWindow(
    start: window.start,
    end: window.end.add(const Duration(hours: 1)),
  );
}

/// What Explore lists: a stretch of time, optionally one format from the
/// chips above the feed, and the narrower choices of the Filters sheet
/// (distance, followed organisers, rating, activity tag and area).
@immutable
class ExploreFilterSelection {
  const ExploreFilterSelection({
    this.timeFilter = defaultExploreTimeFilter,
    this.format,
    this.distanceFilter = ExploreDistanceFilter.any,
    this.highRatedOnly = false,
    this.joinedOnly = false,
    this.activityTag,
    this.area,
  });

  final ExploreTimeFilter timeFilter;

  /// Null lists every format.
  final CatchFormat? format;
  final ExploreDistanceFilter distanceFilter;
  final bool highRatedOnly;
  final bool joinedOnly;
  final String? activityTag;
  final String? area;

  bool get thisWeekOnly => timeFilter == ExploreTimeFilter.thisWeek;

  /// True when the selection differs from the cold-load default.
  bool get hasActiveFilters =>
      timeFilter != defaultExploreTimeFilter ||
      format != null ||
      distanceFilter != ExploreDistanceFilter.any ||
      highRatedOnly ||
      joinedOnly ||
      activityTag != null ||
      area != null;

  /// Active filters that actually narrow the **club** list. Distance is
  /// excluded on purpose: clubs carry no coordinates, so distance only narrows
  /// the events feed. Including it here would make a distance-only selection
  /// silently start applying the time window to the club list (and rebuild it)
  /// while doing nothing for distance.
  bool get hasActiveOrganizerFilters =>
      timeFilter != defaultExploreTimeFilter ||
      highRatedOnly ||
      joinedOnly ||
      activityTag != null ||
      area != null;

  ExploreFilterSelection copyWith({
    ExploreTimeFilter? timeFilter,
    Object? format = unsetSentinel,
    Object? distanceFilter = unsetSentinel,
    bool? highRatedOnly,
    bool? joinedOnly,
    Object? activityTag = unsetSentinel,
    Object? area = unsetSentinel,
  }) {
    return ExploreFilterSelection(
      timeFilter: timeFilter ?? this.timeFilter,
      format: identical(format, unsetSentinel)
          ? this.format
          : format as CatchFormat?,
      distanceFilter: identical(distanceFilter, unsetSentinel)
          ? this.distanceFilter
          : distanceFilter as ExploreDistanceFilter,
      highRatedOnly: highRatedOnly ?? this.highRatedOnly,
      joinedOnly: joinedOnly ?? this.joinedOnly,
      activityTag: identical(activityTag, unsetSentinel)
          ? this.activityTag
          : activityTag as String?,
      area: identical(area, unsetSentinel) ? this.area : area as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ExploreFilterSelection &&
            other.timeFilter == timeFilter &&
            other.format == format &&
            other.distanceFilter == distanceFilter &&
            other.highRatedOnly == highRatedOnly &&
            other.joinedOnly == joinedOnly &&
            other.activityTag == activityTag &&
            other.area == area;
  }

  @override
  int get hashCode => Object.hash(
    timeFilter,
    format,
    distanceFilter,
    highRatedOnly,
    joinedOnly,
    activityTag,
    area,
  );
}

@freezed
abstract class ExploreViewModel with _$ExploreViewModel {
  const ExploreViewModel._();

  const factory ExploreViewModel({
    required List<Organizer> joinedOrganizers,
    required List<Organizer> allOrganizers,
    @Default({}) Set<String> joinedOrganizerIds,
    @Default({}) Set<String> followedOrganizerIds,
  }) = _ExploreViewModel;

  bool get isEmpty => allOrganizers.isEmpty;

  factory ExploreViewModel.partition({
    required List<Organizer> organizers,
    required Set<String> joinedOrganizerIds,
    Set<String>? followedOrganizerIds,
  }) {
    final effectiveFollowedOrganizerIds =
        followedOrganizerIds ?? joinedOrganizerIds;
    final joinedOrganizers = <Organizer>[];
    final activeOrganizerIds = <String>{};

    for (final organizer in organizers) {
      if (joinedOrganizerIds.contains(organizer.id)) {
        joinedOrganizers.add(organizer);
        activeOrganizerIds.add(organizer.id);
      }
    }

    return ExploreViewModel(
      joinedOrganizers: List.unmodifiable(joinedOrganizers),
      allOrganizers: List.unmodifiable(organizers),
      joinedOrganizerIds: activeOrganizerIds,
      followedOrganizerIds: Set.unmodifiable(effectiveFollowedOrganizerIds),
    );
  }
}

/// Holds the currently selected city for club browsing. Uses an
/// internal `_userSelected` flag so GPS auto-detection never overrides a
/// manual user pick.
///
/// Session lifetime: the city is browse state shared by the Explore list, map
/// and city controllers across tab switches, and the next account starts from
/// the market default.
@riverpod
class SelectedExploreCity extends _$SelectedExploreCity {
  bool _userSelected = false;

  @override
  CityData build() {
    ref.retainForCurrentSession();
    return defaultCityDataForMarket();
  }

  void setCity(CityData city) {
    _userSelected = true;
    ref
        .read(selectedExploreCityWasUserSelectedProvider.notifier)
        .markSelected();
    if (state != city) {
      state = city;
      ref.read(exploreSearchQueryProvider.notifier).clear();
      ref.read(exploreFiltersProvider.notifier).clearLocalScope();
    }
  }

  void autoSelectCity(CityData city) {
    if (_userSelected) return;
    if (state != city) {
      state = city;
      ref.read(exploreSearchQueryProvider.notifier).clear();
      ref.read(exploreFiltersProvider.notifier).clearLocalScope();
    }
  }

  void autoSelectCityByName(String? cityName) {
    final city = cityOptionByName(cityName)?.toCityData();
    if (city == null) return;
    autoSelectCity(city);
  }
}

/// Session lifetime: whether the city was picked by hand, which protects that
/// choice from later auto-detection while browsing.
@riverpod
class SelectedExploreCityWasUserSelected
    extends _$SelectedExploreCityWasUserSelected {
  @override
  bool build() {
    ref.retainForCurrentSession();
    return false;
  }

  void markSelected() => state = true;
}

/// Holds the current search query text.
///
/// Session lifetime: the query survives tab switches and Explore route and
/// chrome rebuilds, and the next account starts from an empty search.
@riverpod
class ExploreSearchQuery extends _$ExploreSearchQuery {
  @override
  String build() {
    ref.retainForCurrentSession();
    return '';
  }

  void setQuery(String query) {
    final normalizedQuery = query.trimLeft();
    if (state != normalizedQuery) {
      state = normalizedQuery;
    }
  }

  void clear() => state = '';
}

/// The search query after a short typing pause, trimmed for use as the
/// server-search key.
///
/// Keeps a fast typist from firing one Cloud Function call per keystroke — we
/// issue at most one search per settled phrase. Local substring filtering stays
/// instant because it reads [exploreSearchQueryProvider] directly; only the
/// (networked) server search keys off this debounced value. Short/empty queries
/// settle immediately — a clear shouldn't lag, and [exploreServerSearch] ignores
/// queries under two characters anyway. Longer queries wait out a ~300ms pause;
/// if the query changes again the pending delay is cancelled (via onDispose), so
/// rapid typing collapses to a single server call. Trimming also means a trailing
/// space no longer mints a distinct search key for an otherwise identical query.
@riverpod
Future<String> debouncedExploreSearchQuery(Ref ref) async {
  final query = ref.watch(exploreSearchQueryProvider).trim();
  if (query.length < 2) return query;

  final completer = Completer<void>();
  // ~300ms typing-pause window before the query reaches the network.
  final timer = Timer(CatchMotion.pageStep, completer.complete);
  ref.onDispose(timer.cancel);
  await completer.future;
  return query;
}

/// Session lifetime: filters are browse state shared by the Explore list and
/// map, and the next account starts from the defaults.
@riverpod
class ExploreFilters extends _$ExploreFilters {
  @override
  ExploreFilterSelection build() {
    ref.retainForCurrentSession();
    return const ExploreFilterSelection();
  }

  void setTimeFilter(ExploreTimeFilter filter) {
    if (state.timeFilter == filter) return;
    state = state.copyWith(timeFilter: filter);
  }

  /// Picks one format, or every format with null.
  void setFormat(CatchFormat? format) {
    if (state.format == format) return;
    state = state.copyWith(format: format);
  }

  void toggleTimeFilter(ExploreTimeFilter filter) {
    final isCurrentlyActive = state.timeFilter == filter;
    final next = isCurrentlyActive && filter != defaultExploreTimeFilter
        ? defaultExploreTimeFilter
        : filter;
    setTimeFilter(next);
  }

  void toggleThisWeekOnly() {
    toggleTimeFilter(ExploreTimeFilter.thisWeek);
  }

  void setDistanceFilter(ExploreDistanceFilter filter) {
    state = state.copyWith(distanceFilter: filter);
  }

  /// Applies a user-selected radius only after an exact device location exists.
  ///
  /// Passive Explore reads never prompt for permission. Every production UI
  /// entry point for a non-ANY radius routes through this method so a missing
  /// location cannot silently turn the feed into an empty result set.
  Future<DeviceLocationFailure?> applyDistanceFilter(
    ExploreDistanceFilter filter,
  ) async {
    if (filter == ExploreDistanceFilter.any) {
      setDistanceFilter(filter);
      return null;
    }

    final locationController = ref.read(deviceLocationProvider.notifier);
    var location = ref.read(deviceLocationProvider).asData?.value;
    DeviceLocationRequestResult? requestResult;
    if (location == null) {
      requestResult = await locationController.request();
      location = requestResult.location;
    }
    if (location == null) {
      return requestResult?.failure ?? DeviceLocationFailure.unavailable;
    }

    setDistanceFilter(filter);
    return null;
  }

  void toggleDistanceFilter(ExploreDistanceFilter filter) {
    final next = state.distanceFilter == filter
        ? ExploreDistanceFilter.any
        : filter;
    setDistanceFilter(next);
  }

  void toggleHighRatedOnly() {
    state = state.copyWith(highRatedOnly: !state.highRatedOnly);
  }

  void toggleJoinedOnly() {
    state = state.copyWith(joinedOnly: !state.joinedOnly);
  }

  void toggleActivityTag(String tag) {
    final next = _normalizeFilterValue(tag);
    if (next == null) return;
    state = state.copyWith(
      activityTag: exploreFilterValuesMatch(state.activityTag, next)
          ? null
          : next,
    );
  }

  void toggleArea(String area) {
    final next = _normalizeFilterValue(area);
    if (next == null) return;
    state = state.copyWith(
      area: exploreFilterValuesMatch(state.area, next) ? null : next,
    );
  }

  void clearLocalScope() {
    if (state.activityTag == null &&
        state.area == null &&
        state.distanceFilter == ExploreDistanceFilter.any) {
      return;
    }
    state = state.copyWith(
      activityTag: null,
      area: null,
      distanceFilter: ExploreDistanceFilter.any,
    );
  }

  void clear() {
    state = const ExploreFilterSelection();
  }
}

/// Algolia swap point: replace this provider's body to use a remote search
/// index. The VM and screen are not affected.
///
/// **Pattern D variant:** Combines location-filtered clubs with client-side
/// search to produce a filtered list for the UI.
@riverpod
AsyncValue<List<Organizer>> exploreSourceOrganizers(Ref ref) {
  final city = ref.watch(selectedExploreCityProvider);
  final locationOrganizersAsync = ref.watch(
    watchOrganizersByLocationProvider(city.effectiveMarketId),
  );
  final locationOrganizersState = catchAsyncStateFromAsyncValue(
    locationOrganizersAsync,
  );

  if (locationOrganizersState.isLoading) {
    return const AsyncLoading();
  }
  if (locationOrganizersState.hasError) {
    return AsyncError(
      locationOrganizersState.error!,
      locationOrganizersState.stackTrace ?? StackTrace.current,
    );
  }
  final locationOrganizers =
      locationOrganizersState.value ?? const <Organizer>[];
  return AsyncData(List.unmodifiable(locationOrganizers));
}

@riverpod
AsyncValue<List<Organizer>> filteredExploreOrganizers(Ref ref) {
  final city = ref.watch(selectedExploreCityProvider);
  final query = ref.watch(exploreSearchQueryProvider);
  final organizersAsync = ref.watch(exploreSourceOrganizersProvider);
  final organizersState = catchAsyncStateFromAsyncValue(organizersAsync);
  final normalizedQuery = query.trim().toLowerCase();

  if (organizersState.isLoading) return const AsyncLoading();
  if (organizersState.hasError) {
    return AsyncError(
      organizersState.error!,
      organizersState.stackTrace ?? StackTrace.current,
    );
  }

  final sourceOrganizers = organizersState.value ?? const <Organizer>[];
  if (normalizedQuery.isEmpty) {
    return AsyncData(sourceOrganizers);
  }

  final localFallback = sourceOrganizers
      .where(
        (organizer) =>
            matchesExploreOrganizerSearchQuery(organizer, normalizedQuery),
      )
      .toList(growable: false);
  // Server search keys off the debounced query so typing doesn't fire a
  // Cloud Function call per keystroke. Until it settles, `localFallback`
  // (computed from the live query above) keeps results responsive.
  final debouncedQueryState = catchAsyncStateFromAsyncValue(
    ref.watch(debouncedExploreSearchQueryProvider),
  );
  final debouncedQuery = debouncedQueryState.value ?? '';
  if (debouncedQuery.length < 2) {
    return AsyncData(localFallback);
  }
  final searchAsync = ref.watch(
    exploreServerSearchProvider(
      query: debouncedQuery,
      cityName: city.effectiveMarketId,
    ),
  );
  final searchState = catchAsyncStateFromAsyncValue(searchAsync);

  if (searchState.isLoading) {
    return AsyncData(localFallback);
  }
  if (searchState.hasError) {
    return AsyncData(localFallback);
  }

  final searchResult = searchState.value;
  if (searchResult == null) {
    return AsyncData(localFallback);
  }

  final searchedOrganizersAsync = ref.watch(
    watchOrganizersByIdsProvider(
      OrganizersByIdQuery(searchResult.organizerIds),
    ),
  );
  final searchedOrganizersState = catchAsyncStateFromAsyncValue(
    searchedOrganizersAsync,
  );
  if (searchedOrganizersState.isLoading) {
    return const AsyncLoading();
  }
  if (searchedOrganizersState.hasError) {
    return AsyncData(localFallback);
  }

  final rankedMatches = _rankOrganizersById(
    ids: searchResult.organizerIds,
    organizers: searchedOrganizersState.value ?? const <Organizer>[],
  );
  return AsyncData(rankedMatches);
}

List<Organizer> _rankOrganizersById({
  required List<String> ids,
  required List<Organizer> organizers,
}) {
  final byId = {for (final organizer in organizers) organizer.id: organizer};
  return [
    for (final id in ids)
      if (byId[id] != null) byId[id]!,
  ];
}

/// **Pattern D: View-model provider**
///
/// Combines the signed-in user, membership edges, and filtered club streams into
/// a
/// [ExploreViewModel] that partitions clubs into joined and discover
/// lists for the UI.
@riverpod
AsyncValue<ExploreViewModel> exploreOrganizersViewModel(Ref ref) {
  final filteredAsync = ref.watch(filteredExploreOrganizersProvider);
  final filteredState = catchAsyncStateFromAsyncValue(filteredAsync);
  final browseFilters = ref.watch(exploreFiltersProvider);

  if (filteredState.isLoading) {
    return const AsyncLoading();
  }
  if (filteredState.hasError) {
    return AsyncError(
      filteredState.error!,
      filteredState.stackTrace ?? StackTrace.current,
    );
  }

  final sourceOrganizers = filteredState.value ?? const <Organizer>[];
  if (sourceOrganizers.isEmpty) {
    return const AsyncData(
      ExploreViewModel(joinedOrganizers: [], allOrganizers: []),
    );
  }

  final uidAsync = ref.watch(uidProvider);
  final uidState = catchAsyncStateFromAsyncValue(uidAsync);
  if (uidState.isLoading) {
    return const AsyncLoading();
  }
  if (uidState.hasError) {
    return AsyncError(
      uidState.error!,
      uidState.stackTrace ?? StackTrace.current,
    );
  }

  final uid = uidState.value;
  final followedOrganizerIdsAsync = ref.watch(
    currentUserFollowedOrganizerIdsProvider,
  );
  final followedOrganizerIdsState = catchAsyncStateFromAsyncValue(
    followedOrganizerIdsAsync,
  );

  if (uid != null && followedOrganizerIdsState.isLoading) {
    return const AsyncLoading();
  }
  if (uid != null && followedOrganizerIdsState.hasError) {
    return AsyncError(
      followedOrganizerIdsState.error!,
      followedOrganizerIdsState.stackTrace ?? StackTrace.current,
    );
  }

  final followedOrganizerIds = followedOrganizerIdsState.value ?? <String>{};
  final joinedOrganizerIds = followedOrganizerIds;
  final organizers = applyExploreFilters(
    organizers: sourceOrganizers,
    filters: browseFilters,
    joinedOrganizerIds: joinedOrganizerIds,
  );

  return AsyncData(
    ExploreViewModel.partition(
      organizers: organizers,
      joinedOrganizerIds: joinedOrganizerIds,
      followedOrganizerIds: followedOrganizerIds,
    ),
  );
}

bool matchesExploreOrganizerSearchQuery(
  Organizer organizer,
  String normalizedQuery,
) {
  return organizer.name.toLowerCase().contains(normalizedQuery) ||
      organizer.area.toLowerCase().contains(normalizedQuery) ||
      organizer.displayHostName.toLowerCase().contains(normalizedQuery) ||
      organizer.tags.any((tag) => tag.toLowerCase().contains(normalizedQuery));
}

List<Organizer> applyExploreFilters({
  required List<Organizer> organizers,
  required ExploreFilterSelection filters,
  required Set<String> joinedOrganizerIds,
  DateTime? now,
}) {
  if (!filters.hasActiveOrganizerFilters) return organizers;

  final referenceNow = now ?? DateTime.now();
  return organizers
      .where((organizer) {
        if (!_organizerMatchesTimeFilter(
          organizer,
          filters.timeFilter,
          referenceNow,
        )) {
          return false;
        }
        return organizerMatchesScopeFilters(
          organizer: organizer,
          filters: filters,
          joinedOrganizerIds: joinedOrganizerIds,
        );
      })
      .toList(growable: false);
}

bool _organizerMatchesTimeFilter(
  Organizer organizer,
  ExploreTimeFilter filter,
  DateTime now,
) {
  final nextEventAt = organizer.nextEventAt;
  if (nextEventAt == null || nextEventAt.isBefore(now)) return false;
  return exploreTimeWindowFor(filter, now).contains(nextEventAt);
}

DateTime _startOfDay(DateTime value) {
  return DateTime(value.year, value.month, value.day);
}

String? _normalizeFilterValue(String? value) {
  final normalized = value?.trim();
  if (normalized == null || normalized.isEmpty) return null;
  return normalized;
}
