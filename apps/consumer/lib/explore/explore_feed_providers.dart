import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/viewer_event_availability.dart';
import 'package:catch_consumer_app/explore/explore_discovery_window_controller.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_filter_logic.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_discovery/data/explore_recommendations_repository.dart';
import 'package:catch_discovery/data/explore_search_repository.dart';
import 'package:catch_discovery/data/saved_event_repository.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_discovery/domain/saved_event.dart';
import 'package:catch_events/data/external_event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_organizers/data/organizer_follow_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/cache/cache_time_bucket.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'explore_feed_providers.g.dart';

/// Shared wall-clock snapshot for one mounted Explore surface.
///
/// Keeping the query window and date-strip labels on the same provider avoids
/// midnight drift and gives capture/tests one explicit deterministic seam.
///
/// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
/// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.
///
/// It moves on when a guest comes back to a stale Explore, with the lists.
@riverpod
DateTime exploreDiscoveryReferenceNow(Ref ref) {
  ref.retain(CachePolicies.discovery);
  return CacheTimeBucket.minute(ref.watch(appClockProvider).now()).start;
}

@riverpod
AsyncValue<String?> exploreViewerCohortId(Ref ref) {
  final uidAsync = ref.watch(uidProvider);
  final uidState = catchAsyncStateFromAsyncValue(uidAsync);
  if (uidState.isLoading) return const AsyncLoading();
  if (uidState.hasError) {
    return AsyncError(
      uidState.error!,
      uidState.stackTrace ?? StackTrace.current,
    );
  }
  if (uidState.value == null) return const AsyncData(null);

  final userProfileAsync = ref.watch(watchUserProfileProvider);
  final userProfileState = catchAsyncStateFromAsyncValue(userProfileAsync);
  if (userProfileState.isLoading) return const AsyncLoading();
  if (userProfileState.hasError) {
    return AsyncError(
      userProfileState.error!,
      userProfileState.stackTrace ?? StackTrace.current,
    );
  }
  final userProfile = userProfileState.value;
  if (userProfile == null) return const AsyncData(null);
  final cohortId = const EventCohortResolver()
      .resolve(EventAttendeeProfile.fromUserProfile(userProfile))
      .id;
  return AsyncData(cohortId);
}

// provider-graph: high-fan-out:exploreFeedViewModelProvider watch -- The dependencies are a cohesive discovery aggregate spanning the window, viewer eligibility, follows, participations, saves, internal and external supply and search. Splitting now would duplicate partial-loading and precedence logic; revisit if a second route needs a stable subset.
@riverpod
AsyncValue<ExploreFeedViewModel> exploreFeedViewModel(Ref ref) {
  final city = ref.watch(selectedExploreCityProvider);
  final query = ref.watch(exploreSearchQueryProvider);
  final filters = ref.watch(exploreFiltersProvider);
  final uidAsync = ref.watch(uidProvider);
  final now = ref.watch(exploreDiscoveryReferenceNowProvider);
  final selectedWindow = exploreTimeWindowFor(filters.timeFilter, now);
  final queryWindow = exploreQueryWindowFor(filters.timeFilter, now);
  final activityKindFilter = _activityKindForFilter(filters.activityTag);
  final distanceFilterKm = exploreDistanceFilterKm(filters.distanceFilter);
  final normalizedQuery = query.trim().toLowerCase();
  final uidState = catchAsyncStateFromAsyncValue(uidAsync);
  // Server search keys off the debounced query so typing doesn't fire a
  // Cloud Function call per keystroke. Local substring matching below uses
  // the live `normalizedQuery`, so the feed stays responsive while it settles.
  final debouncedQueryState = catchAsyncStateFromAsyncValue(
    ref.watch(debouncedExploreSearchQueryProvider),
  );
  final debouncedQuery = debouncedQueryState.value ?? '';
  final searchAsync = debouncedQuery.length < 2
      ? const AsyncData<ExploreSearchResult?>(null)
      : ref.watch(
          exploreServerSearchProvider(
            query: debouncedQuery,
            cityName: city.effectiveMarketId,
          ),
        );
  final searchState = catchAsyncStateFromAsyncValue(searchAsync);
  final searchPending =
      normalizedQuery.length >= 2 &&
      (debouncedQuery.trim().toLowerCase() != normalizedQuery ||
          searchState.isLoading);
  final deviceLocationAsync = distanceFilterKm == null
      ? const AsyncData<LocationCoordinate?>(null)
      : ref.watch(deviceLocationProvider);
  final deviceLocationState = catchAsyncStateFromAsyncValue(
    deviceLocationAsync,
  );

  if (uidState.isLoading || deviceLocationState.isLoading) {
    return const AsyncLoading();
  }
  if (uidState.hasError) {
    return AsyncError(
      uidState.error!,
      uidState.stackTrace ?? StackTrace.current,
    );
  }
  if (deviceLocationState.hasError) {
    return AsyncError(
      deviceLocationState.error!,
      deviceLocationState.stackTrace ?? StackTrace.current,
    );
  }

  final searchResult = searchState.value;
  final serverEventIds = searchResult?.eventIds.toSet();
  final serverOrganizerIds = searchResult?.organizerIds.toSet();

  final uid = uidState.value;
  final viewerCohortIdAsync = uid == null
      ? const AsyncData<String?>(null)
      : ref.watch(exploreViewerCohortIdProvider);
  final userProfileAsync = uid == null
      ? const AsyncData(null)
      : ref.watch(watchUserProfileProvider);
  final followedOrganizerIdsAsync = ref.watch(
    currentUserFollowedOrganizerIdsProvider,
  );
  final participationsAsync = uid == null
      ? const AsyncData<List<EventParticipation>>([])
      : ref.watch(watchEventParticipationsForUserProvider(uid));
  final savedEventEdgesAsync = uid == null
      ? const AsyncData<List<SavedEvent>>([])
      : ref.watch(watchSavedEventsForUserProvider(uid));
  final userProfileState = catchAsyncStateFromAsyncValue(userProfileAsync);
  final viewerCohortIdState = catchAsyncStateFromAsyncValue(
    viewerCohortIdAsync,
  );
  final followedOrganizerIdsState = catchAsyncStateFromAsyncValue(
    followedOrganizerIdsAsync,
  );
  final participationsState = catchAsyncStateFromAsyncValue(
    participationsAsync,
  );
  final savedEventEdgesState = catchAsyncStateFromAsyncValue(
    savedEventEdgesAsync,
  );

  final reads = [
    userProfileState,
    viewerCohortIdState,
    followedOrganizerIdsState,
    participationsState,
    savedEventEdgesState,
  ];
  if (reads.any((read) => read.isLoading)) return const AsyncLoading();
  for (final read in reads) {
    if (read.hasError) {
      return AsyncError(read.error!, read.stackTrace ?? StackTrace.current);
    }
  }

  final followedOrganizerIds = followedOrganizerIdsState.value ?? <String>{};
  final userProfile = userProfileState.value;
  final viewerCohortId = viewerCohortIdState.value;

  // The window is read whole for every format, so picking a format filters
  // what is already loaded instead of reading again. The Filters sheet's
  // activity and distance narrow the read itself.
  final windowRequest = ExploreDiscoveryWindowRequest(
    internalQuery: EventDiscoveryQuery.forCity(
      marketId: city.effectiveMarketId,
      startAt: queryWindow.start,
      endBefore: queryWindow.end,
      activityKinds: [?activityKindFilter],
      center: deviceLocationState.value,
      maxDistanceKm: distanceFilterKm,
      viewerCohortId: viewerCohortId,
    ),
    externalQuery: ExternalEventDiscoveryQuery.forCity(
      citySlug: city.effectiveSlug,
      startAt: queryWindow.start,
      endBefore: queryWindow.end,
      activityKinds: [?activityKindFilter],
    ),
  );
  final discoveryWindowState = catchAsyncStateFromAsyncValue(
    ref.watch(exploreDiscoveryWindowProvider(windowRequest)),
  );
  if (discoveryWindowState.isLoading) return const AsyncLoading();
  if (discoveryWindowState.hasError) {
    return AsyncError(
      discoveryWindowState.error!,
      discoveryWindowState.stackTrace ?? StackTrace.current,
    );
  }
  final discoveryWindow =
      discoveryWindowState.value ??
      (throw StateError(
        'Explore discovery window resolved without data, loading, or error.',
      ));

  final participationByEventId = <String, EventParticipation>{
    for (final participation
        in participationsState.value ?? const <EventParticipation>[])
      participation.eventId: participation,
  };
  // Explore is the city's discovery feed. A booked or saved event shows here
  // when discovery returns it; the guest's own lists read their event cards.
  // A synthetic QA event shows only to a viewer booked on it.
  final eventsById = <String, Event>{
    for (final event in discoveryWindow.internalEvents)
      if (!event.synthetic ||
          participationByEventId[event.id]?.status ==
              EventParticipationStatus.signedUp)
        event.id: event,
  };
  final followedRecommendationsAsync =
      uid == null || followedOrganizerIds.isEmpty
      ? const AsyncData<List<ExploreEventRecommendationCandidate>>([])
      : ref.watch(
          exploreRecommendedEventsProvider(
            ExploreRecommendationsQuery(
              userId: uid,
              followedOrganizerIds: followedOrganizerIds,
            ),
          ),
        );
  final followedRecommendationsState = catchAsyncStateFromAsyncValue(
    followedRecommendationsAsync,
  );
  if (followedRecommendationsState.isLoading) return const AsyncLoading();
  if (followedRecommendationsState.hasError) {
    return AsyncError(
      followedRecommendationsState.error!,
      followedRecommendationsState.stackTrace ?? StackTrace.current,
    );
  }
  final savedEventIds =
      savedEventEdgesState.value
          ?.map((savedEvent) => savedEvent.eventId)
          .toSet() ??
      <String>{};
  // Search results are the primary content while a search is on, so they
  // block and surface errors.
  final searchEventsAsync =
      searchResult == null || searchResult.eventIds.isEmpty
      ? const AsyncData<List<Event>>([])
      : ref.watch(
          watchExploreSearchEventsProvider(
            ExploreSearchEventsQuery(searchResult.eventIds),
          ),
        );
  final searchEventsState = catchAsyncStateFromAsyncValue(searchEventsAsync);
  if (searchEventsState.isLoading) return const AsyncLoading();
  if (searchEventsState.hasError) {
    return AsyncError(
      searchEventsState.error!,
      searchEventsState.stackTrace ?? StackTrace.current,
    );
  }

  for (final candidate
      in followedRecommendationsState.value ??
          const <ExploreEventRecommendationCandidate>[]) {
    eventsById.putIfAbsent(candidate.event.id, () => candidate.event);
  }
  for (final event in searchEventsState.value ?? const <Event>[]) {
    eventsById[event.id] = event;
  }
  final format = filters.format;
  final deviceLocation = deviceLocationState.value;
  final items =
      eventsById.values
          .where(
            (event) =>
                event.isUpcomingAt(now) &&
                selectedWindow.contains(event.startTime) &&
                (format == null ||
                    catchFormatForActivity(event.activityKind) == format),
          )
          .map((event) {
            // The organizer comes from the summary the event carries; an
            // event without one reads as a hidden organizer and is not
            // listed.
            final organizer = exploreOrganizerOf(event);
            final participation = participationByEventId[event.id];
            final isSignedUpSyntheticFixture =
                event.synthetic &&
                participation?.status == EventParticipationStatus.signedUp;
            if (event.synthetic && !isSignedUpSyntheticFixture) return null;
            if (organizer == null ||
                (!organizer.isPubliclyBrowseable &&
                    !isSignedUpSyntheticFixture)) {
              return null;
            }
            final isOrganizerMember = followedOrganizerIds.contains(
              event.organizerId,
            );
            return ExploreEventItem(
              event: event,
              organizer: organizer,
              availability: resolveViewerEventAvailability(
                event: event,
                userProfile: userProfile,
                participation: participation,
                isSaved: savedEventIds.contains(event.id),
                isOrganizerMember: isOrganizerMember,
                now: now,
              ),
              isJoinedOrganizerMember: isOrganizerMember,
              distanceFromUserKm: _distanceFromUserKm(
                event: event,
                deviceLocation: deviceLocation,
              ),
            );
          })
          .nonNulls
          .where(
            (item) => _matchesOrganizerScopeFilters(
              organizer: item.organizer,
              filters: filters,
              joinedOrganizerIds: followedOrganizerIds,
              activityKindFilter: activityKindFilter,
            ),
          )
          .where((item) => _matchesDistanceFilter(item, distanceFilterKm))
          .where(
            (item) => _matchesSearch(
              item,
              normalizedQuery,
              serverEventIds: serverEventIds,
              serverOrganizerIds: serverOrganizerIds,
            ),
          )
          .toList()
        ..sort((a, b) => a.event.startTime.compareTo(b.event.startTime));
  final externalItems =
      discoveryWindow.externalEvents
          .where(
            (event) =>
                event.isUpcomingAt(now) &&
                selectedWindow.contains(event.startTime) &&
                (format == null ||
                    catchFormatForActivity(event.activityKind) == format),
          )
          .map(
            (event) => ExploreExternalEventItem(
              event: event,
              distanceFromUserKm: _externalDistanceFromUserKm(
                event: event,
                deviceLocation: deviceLocation,
              ),
            ),
          )
          .where(
            (item) => _matchesExternalDistanceFilter(item, distanceFilterKm),
          )
          .where((item) => _matchesExternalSearch(item, normalizedQuery))
          .toList()
        ..sort((a, b) => a.event.startTime.compareTo(b.event.startTime));

  return AsyncData(
    ExploreFeedViewModel(
      items: List.unmodifiable(items),
      externalItems: List.unmodifiable(externalItems),
      isExhaustive: discoveryWindow.isExhaustive,
      isLoadingMore: discoveryWindow.isLoadingMore,
      windowRequest: windowRequest,
      searchPending: searchPending,
      searchError: searchPending ? null : searchState.error,
    ),
  );
}

bool _matchesOrganizerScopeFilters({
  required Organizer organizer,
  required ExploreFilterSelection filters,
  required Set<String> joinedOrganizerIds,
  required ActivityKind? activityKindFilter,
}) {
  // When the selected tag resolves to a concrete ActivityKind the events query
  // already filtered on it, so the club need not also carry the tag as text.
  return organizerMatchesScopeFilters(
    organizer: organizer,
    filters: filters,
    joinedOrganizerIds: joinedOrganizerIds,
    activityHandledByEventFilter: activityKindFilter != null,
  );
}

bool _matchesDistanceFilter(ExploreEventItem item, double? maxKm) {
  if (maxKm == null) return true;
  final distance = item.distanceFromUserKm;
  return distance != null && distance <= maxKm;
}

bool _matchesExternalDistanceFilter(
  ExploreExternalEventItem item,
  double? maxKm,
) {
  if (maxKm == null) return true;
  final distance = item.distanceFromUserKm;
  return distance != null && distance <= maxKm;
}

double? _distanceFromUserKm({
  required Event event,
  required LocationCoordinate? deviceLocation,
}) {
  if (deviceLocation == null) return null;
  final eventLocation = LocationCoordinate.fromNullable(
    latitude: event.effectiveStartingPointLat,
    longitude: event.effectiveStartingPointLng,
  );
  if (eventLocation == null) return null;
  return deviceLocation.distanceTo(eventLocation) / 1000;
}

double? _externalDistanceFromUserKm({
  required ExternalEvent event,
  required LocationCoordinate? deviceLocation,
}) {
  if (deviceLocation == null) return null;
  final eventLocation = LocationCoordinate.fromNullable(
    latitude: event.latitude,
    longitude: event.longitude,
  );
  if (eventLocation == null) return null;
  return deviceLocation.distanceTo(eventLocation) / 1000;
}

bool _matchesSearch(
  ExploreEventItem item,
  String normalizedQuery, {
  Set<String>? serverEventIds,
  Set<String>? serverOrganizerIds,
}) {
  if (normalizedQuery.isEmpty) return true;
  if (serverEventIds != null || serverOrganizerIds != null) {
    return (serverEventIds?.contains(item.event.id) ?? false) ||
        (serverOrganizerIds?.contains(item.organizer.id) ?? false);
  }
  final event = item.event;
  final organizer = item.organizer;
  final searchable = [
    event.title,
    event.locationName,
    event.description,
    event.eventFormat.label,
    event.pace.label,
    organizer.name,
    organizer.area,
    organizer.displayHostName,
    ...organizer.tags,
  ].join(' ').toLowerCase();
  return searchable.contains(normalizedQuery);
}

bool _matchesExternalSearch(
  ExploreExternalEventItem item,
  String normalizedQuery,
) {
  if (normalizedQuery.isEmpty) return true;
  final event = item.event;
  final searchable = [
    event.title,
    event.description,
    event.meetingPoint,
    event.locationDetails,
    event.activityKind.label,
    event.platformLabel,
  ].whereType<String>().join(' ').toLowerCase();
  return searchable.contains(normalizedQuery);
}

ActivityKind? _activityKindForFilter(String? value) {
  final normalized = value?.trim().toLowerCase();
  if (normalized == null || normalized.isEmpty) return null;
  for (final kind in ActivityKind.values) {
    if (kind.name.toLowerCase() == normalized ||
        kind.label.toLowerCase() == normalized) {
      return kind;
    }
  }
  return null;
}

/// Explore's "For you" rail: upcoming events from the organisers the viewer
/// follows, ranked by the viewer's distance, pace, usual time of day and how
/// near they start. Empty for a signed-out viewer or one who follows nobody.
@riverpod
AsyncValue<List<ExploreEventRecommendation>> exploreRecommendations(Ref ref) {
  final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
  final followedState = catchAsyncStateFromAsyncValue(
    ref.watch(currentUserFollowedOrganizerIdsProvider),
  );
  if (uidState.isLoading || followedState.isLoading) {
    return const AsyncLoading();
  }
  for (final state in [uidState, followedState]) {
    if (state.hasError) {
      return AsyncError(state.error!, state.stackTrace ?? StackTrace.current);
    }
  }
  final uid = uidState.value;
  final followedOrganizerIds = followedState.value ?? const <String>{};
  if (uid == null || followedOrganizerIds.isEmpty) {
    return const AsyncData(<ExploreEventRecommendation>[]);
  }

  final viewerState = catchAsyncStateFromAsyncValue(
    ref.watch(watchUserProfileProvider),
  );
  // The guest's own event cards are enough for the time-of-day signal.
  final signedUpState = catchAsyncStateFromAsyncValue(
    ref.watch(watchSignedUpEventCardsProvider(uid)),
  );
  final attendedState = catchAsyncStateFromAsyncValue(
    ref.watch(watchAttendedEventCardsProvider(uid)),
  );
  final candidatesState = catchAsyncStateFromAsyncValue(
    ref.watch(
      exploreRecommendedEventsProvider(
        ExploreRecommendationsQuery(
          userId: uid,
          followedOrganizerIds: followedOrganizerIds,
        ),
      ),
    ),
  );
  final reads = [viewerState, signedUpState, attendedState, candidatesState];
  if (reads.any((state) => state.isLoading)) return const AsyncLoading();
  for (final state in reads) {
    if (state.hasError) {
      return AsyncError(state.error!, state.stackTrace ?? StackTrace.current);
    }
  }

  final signedUp = signedUpState.value ?? const <GuestEventCard>[];
  return AsyncData(
    rankExploreEventRecommendations(
      candidates:
          candidatesState.value ??
          const <ExploreEventRecommendationCandidate>[],
      signedUpEventIds: {for (final card in signedUp) card.eventId},
      attendedEvents: attendedState.value ?? const <GuestEventCard>[],
      signedUpEvents: signedUp,
      viewer: viewerState.value,
      now: ref.watch(exploreDiscoveryReferenceNowProvider),
    ),
  );
}
