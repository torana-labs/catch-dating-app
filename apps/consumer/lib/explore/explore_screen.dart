import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_connections/domain/cross_paths_suggestion.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_explore_card.dart';
import 'package:catch_consumer_app/explore/explore_body.dart';
import 'package:catch_consumer_app/explore/explore_city_controller.dart';
import 'package:catch_consumer_app/explore/explore_cross_paths_provider.dart';
import 'package:catch_consumer_app/explore/explore_discovery_window_controller.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_organizer_display_state.dart';
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_city_picker.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_consumer_app/home/near_you_events.dart';
import 'package:catch_consumer_app/home/widgets/near_you_section.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_discovery/data/explore_recommendations_repository.dart';
import 'package:catch_discovery/data/explore_search_repository.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/actions/organizer_follow_controller.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/event_detail_route_transition.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/provider_settled.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Explore: the city's coming week, by format, and the organisers near you.
///
/// It watches the feed and organiser compositions, builds [ExploreState] and
/// turns the body's callbacks into navigation. On compact and medium windows
/// the search sits in the body with the Filter button inside it, and the map
/// opens from the floating Map button; on expanded windows all three are in
/// the top bar.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key, this.now});

  /// A fixed clock for previews and tests; null follows the feed's clock.
  final DateTime? now;

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  bool _guestJoinedFilterResetQueued = false;
  final Set<String> _loggedCrossPathsImpressions = <String>{};
  late final AppLifecycleListener _appReturn;

  @override
  void initState() {
    super.initState();
    _appReturn = AppLifecycleListener(onResume: _refreshIfStale);
  }

  @override
  void dispose() {
    _appReturn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.watch(exploreCityControllerProvider);
    final DateTime now =
        widget.now ?? ref.watch(exploreDiscoveryReferenceNowProvider);
    final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final city = ref.watch(selectedExploreCityProvider);
    final filters = ref.watch(exploreFiltersProvider);
    final query = ref.watch(exploreSearchQueryProvider);
    final cityListState = catchAsyncStateFromAsyncValue(
      ref.watch(cityListProvider),
    );
    final cityPicker = ExploreCityPickerState.from(
      selectedCity: city,
      cities: cityListState.value ?? const <CityData>[],
      cityListLoading: cityListState.isLoading,
      cityListError: cityListState.hasError ? cityListState.error : null,
    );
    final feedState = catchAsyncStateFromAsyncValue(
      ref.watch(exploreFeedViewModelProvider),
    );
    // Following-only needs an account: a signed-out viewer never sees it
    // applied, and a stale choice is cleared after the frame.
    final showAccountControls = exploreShowsAccountControls(
      authResolved: uidState.hasData,
      uid: uidState.value,
    );
    if (uidState.value == null && uidState.hasData && filters.joinedOnly) {
      _scheduleGuestJoinedFilterReset();
    }
    final visibleFilters = showAccountControls
        ? filters
        : filters.copyWith(joinedOnly: false);
    final crossPathsState = catchAsyncStateFromAsyncValue(
      ref.watch(exploreCrossPathsSuggestionsProvider),
    );
    final state = ExploreState.from(
      city: city,
      filters: visibleFilters,
      query: query,
      feed: feedState,
      organizers: catchAsyncStateFromAsyncValue(
        ref.watch(exploreOrganizersViewModelProvider),
      ),
      now: now,
      authResolved: uidState.hasData,
      uid: uidState.value,
      crossPathsSuggestions:
          crossPathsState.value ?? const <CrossPathsSuggestion>[],
      recommendations: catchAsyncStateFromAsyncValue(
        ref.watch(exploreRecommendationsProvider),
      ),
    );
    final filterButton = ExploreFilterRailState.from(
      visibleFilters.copyWith(timeFilter: defaultExploreTimeFilter),
      l10n: l10n,
    );
    void selectCity(CityData selected) =>
        ref.read(selectedExploreCityProvider.notifier).setCity(selected);
    void setQuery(String value) =>
        ref.read(exploreSearchQueryProvider.notifier).setQuery(value);
    final canOpenMap = state.mappableCount > 0;
    void openMap() => context.pushNamed(Routes.exploreMapScreen.name);

    final filtersNotifier = ref.read(exploreFiltersProvider.notifier);
    final body = ExploreBody(
      state: state,
      now: now,
      onQueryChanged: setQuery,
      filterCount: filterButton.activeCount,
      onFilter: _openFilters,
      onFormatSelected: (format) =>
          ref.read(exploreFiltersProvider.notifier).setFormat(format),
      onTimeSelected: (filter) =>
          ref.read(exploreFiltersProvider.notifier).setTimeFilter(filter),
      onOpenEntry: _openEntry,
      onOpenPersonEvent: (person) => _openCrossPathsEvent(person),
      onOpenPerson: _openCrossPathsProfile,
      onPersonSeen: _logCrossPathsImpression,
      onOpenRecommendation: _openRecommendation,
      filterActions: ExploreFilterActions(
        showJoinedOnly: showAccountControls,
        onDistanceFilterSelected: (filter) =>
            unawaited(_applyDistanceFilter(filter)),
        onToggleJoinedOnly: filtersNotifier.toggleJoinedOnly,
        onToggleHighRatedOnly: filtersNotifier.toggleHighRatedOnly,
        onToggleActivityTag: filtersNotifier.toggleActivityTag,
        onToggleArea: filtersNotifier.toggleArea,
        onClearFilters: filtersNotifier.clear,
      ),
      onOpenOrganizer: (entry) => context.pushNamed(
        Routes.organizerDetailScreen.name,
        pathParameters: {'organizerId': entry.organizer.id},
        extra: entry.organizer,
      ),
      onFollow: _follow,
      onLoadMore: () => unawaited(_loadMore()),
      onChangeCity: cityPicker.enabled
          ? () => unawaited(
              showExploreCityPickerSheet(
                context: context,
                state: cityPicker,
                onSelected: selectCity,
              ),
            )
          : null,
      onRetry: (target) => _retry(target, state.error, city),
      // A search or filters with no match still leave the city's week.
      nearby: [
        if (state.status == ExploreStatus.empty &&
            (state.searching ||
                state.sheetFilterCount > 0 ||
                state.format != null))
          if (ref.watch(nearYouEventsProvider(marketId: city.effectiveMarketId))
              case (city: final named, :final events)
              when events.data?.isNotEmpty ?? false)
            NearYouSection(
              events: events,
              city: named,
              onOpenEvent: _openNearbyEvent,
              onRetry: () => ref.invalidate(discoverableEventsProvider),
            ),
      ],
    );

    return CatchRoot(
      child: Builder(
        builder: (context) {
          // The root measures the window, so its size class is read below it.
          final expanded =
              CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
          return CatchScreen(
            key: const ValueKey<String>('explore-screen'),
            topBar: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: l10n.exploreTitle,
              search: expanded
                  ? CatchTopBarSearch(
                      copy: catchSearchFieldCopy(l10n),
                      contract: CatchContractConstraints
                          .exploreSearchCallablePayloadQuery,
                      value: query,
                      placeholder: l10n.exploreSearchPlaceholder,
                      tooltip: l10n.exploreSearchPlaceholder,
                      onChanged: setQuery,
                    )
                  : null,
              // No Map button when no event on screen has a place on the map.
              button: expanded && canOpenMap
                  ? CatchTopBarButton(
                      key: const ValueKey<String>('explore-map'),
                      label: l10n.exploreMap,
                      icon: CatchIcons.map,
                      onPressed: openMap,
                    )
                  : null,
              actions: [
                if (expanded && state.status != ExploreStatus.launching)
                  CatchIconAction.counted(
                    key: const ValueKey<String>('explore-filter-button'),
                    icon: CatchIcons.filters,
                    count: filterButton.activeCount,
                    tooltip: filterButton.filterButtonSemanticLabel,
                    onPressed: _openFilters,
                  ),
                ExploreCityButton(state: cityPicker, onSelected: selectCity),
              ],
            ),
            body: body,
            onRefresh: _pullToRefresh,
            floatingAction: expanded || !canOpenMap
                ? null
                : CatchFloatingAction(
                    key: const ValueKey<String>('explore-map'),
                    label: l10n.exploreMap,
                    icon: CatchIcons.map,
                    onPressed: openMap,
                  ),
          );
        },
      ),
    );
  }

  /// The lists are read once, not listened to. Coming back to the tab checks
  /// their age through the reads' own policy; coming back to the app with
  /// Explore on screen checks it here.
  void _refreshIfStale() {
    final readAt = ref.read(exploreDiscoveryReferenceNowProvider);
    final now = ref.read(appClockProvider).now();
    if (CachePolicies.discovery.isStale(readAt, now)) _refreshReads();
  }

  void _refreshReads() {
    final feed = exploreFeedViewModelProvider;
    final shown = ref.read(feed).value?.windowRequest;
    ref.invalidate(exploreDiscoveryReferenceNowProvider);
    ref.invalidate(exploreServerSearchProvider);
    ref.invalidate(exploreRecommendedEventsProvider);
    // Once the time moves the list on, the feed reads a new one by itself and
    // the old one need not be read again.
    if (shown == null || ref.read(feed).value?.windowRequest == shown) {
      ref.invalidate(exploreDiscoveryWindowProvider);
    }
  }

  /// The events on screen stay while the lists are read again; the pull ends
  /// when they are in, or at the refresh deadline.
  Future<void> _pullToRefresh() async {
    _refreshReads();
    final deadline = CachePolicies.discovery.refresh;
    await untilSettled(
      ref,
      exploreFeedViewModelProvider,
      isSettled: (feed) => !catchAsyncStateFromAsyncValue(feed).isLoading,
      deadline: deadline,
    );
    if (!mounted) return;
    final request = ref.read(exploreFeedViewModelProvider).value?.windowRequest;
    if (request == null) return;
    final window = exploreDiscoveryWindowProvider(request);
    await untilSettled(
      ref,
      window,
      isSettled: (value) => !value.isLoading,
      deadline: deadline,
    );
    if (!mounted) return;
    final refreshed = catchAsyncStateFromAsyncValue(ref.read(window));
    if (!refreshed.hasStaleError) return;
    showCatchNoticeError(
      context,
      refreshed.error!,
      errorContext: AppErrorContext.explore,
    );
  }

  void _retry(ExploreRetryTarget target, Object? error, CityData city) {
    switch (target) {
      case ExploreRetryTarget.search:
        ref.invalidate(exploreServerSearchProvider);
      case ExploreRetryTarget.organizers:
        ref.invalidate(
          watchOrganizersByLocationProvider(city.effectiveMarketId),
        );
        ref.retryFailedReads(
          error ??
              catchAsyncStateFromAsyncValue(
                ref.read(exploreOrganizersViewModelProvider),
              ).error,
          composition: exploreOrganizersViewModelProvider,
        );
      case ExploreRetryTarget.feed:
        ref.invalidate(exploreDiscoveryWindowProvider);
        ref.invalidate(
          watchOrganizersByLocationProvider(city.effectiveMarketId),
        );
        ref.retryFailedReads(error, composition: exploreFeedViewModelProvider);
    }
  }

  void _openNearbyEvent(Event event) => context.pushNamed(
    Routes.eventDetailScreen.name,
    pathParameters: event.detailRouteParameters,
    extra: EventDetailRouteExtra(initialEvent: event),
  );

  void _openRecommendation(ExploreEventRecommendation recommendation) {
    final event = recommendation.event;
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.exploreEventOpened,
          parameters: {
            AnalyticsParameters.eventId: event.id,
            AnalyticsParameters.organizerId: event.organizerId,
            AnalyticsParameters.exploreSource: 'for_you',
            AnalyticsParameters.activityKind: event.activityKind.name,
          },
        );
    context.pushNamed(
      Routes.eventDetailScreen.name,
      pathParameters: event.detailRouteParameters,
      extra: EventDetailRouteExtra(initialEvent: event),
    );
  }

  void _openEntry(ExploreEntry entry) {
    final analytics = ref.read(appAnalyticsProvider);
    final item = entry.item;
    if (item != null) {
      analytics.logEvent(
        AnalyticsEvents.exploreEventOpened,
        parameters: {
          AnalyticsParameters.eventId: item.event.id,
          AnalyticsParameters.organizerId: item.organizer.id,
          AnalyticsParameters.exploreSource: 'feed',
          AnalyticsParameters.activityKind: item.event.activityKind.name,
          AnalyticsParameters.availabilityStatus:
              item.availability?.status.name,
        },
      );
      context.pushNamed(
        Routes.eventDetailScreen.name,
        pathParameters: item.event.detailRouteParameters,
        extra: EventDetailRouteExtra(initialEvent: item.event),
      );
      return;
    }
    final event = entry.external!.event;
    final uri = event.primaryExternalUri;
    if (uri == null) return;
    analytics.logEvent(
      AnalyticsEvents.exploreEventOpened,
      parameters: {
        AnalyticsParameters.eventId: event.id,
        AnalyticsParameters.exploreSource: 'external',
        AnalyticsParameters.activityKind: event.activityKind.name,
      },
    );
    unawaited(ref.read(externalLinkControllerProvider).openExternal(uri));
  }

  void _follow(ExploreOrganizerEntry entry) {
    final organizerId = entry.organizer.id;
    final follow = entry.follow;
    if (follow == ExploreOrganizerMembershipActionState.hidden) return;
    if (follow == ExploreOrganizerMembershipActionState.signInGate) {
      context.go(
        Uri(
          path: Routes.authScreen.path,
          queryParameters: {'from': Routes.exploreScreen.path},
        ).toString(),
      );
      return;
    }
    final following = follow == ExploreOrganizerMembershipActionState.following;
    final mutation = following
        ? OrganizerFollowController.leaveMutation(organizerId)
        : OrganizerFollowController.joinMutation(organizerId);
    unawaited(
      mutation
          .run(ref, (transaction) async {
            final controller = transaction.get(
              organizerFollowControllerProvider.notifier,
            );
            await (following
                ? controller.leave(organizerId)
                : controller.join(organizerId));
          })
          .catchError((Object error) {
            if (!mounted) return;
            showCatchNoticeError(
              context,
              error,
              errorContext: AppErrorContext.organizer,
            );
          }),
    );
  }

  Future<void> _loadMore() async {
    final feed = ref.read(exploreFeedViewModelProvider).value;
    final request = feed?.windowRequest;
    if (feed == null ||
        request == null ||
        !feed.hasMore ||
        feed.isLoadingMore) {
      return;
    }
    try {
      await ref
          .read(exploreDiscoveryWindowProvider(request).notifier)
          .loadNext();
    } catch (error) {
      if (!mounted) return;
      showCatchNoticeError(
        context,
        error,
        errorContext: AppErrorContext.explore,
        onRetry: () => unawaited(_loadMore()),
      );
    }
  }

  /// The Filters sheet: distance, followed organisers, rating, activity and
  /// area, with a live count of what they leave.
  void _openFilters() {
    unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => Consumer(
          builder: (sheetContext, ref, _) {
            final liveFilters = ref.watch(exploreFiltersProvider);
            final liveFeedState = catchAsyncStateFromAsyncValue(
              ref.watch(exploreFeedViewModelProvider),
            );
            final sourceOrganizers = catchAsyncStateFromAsyncValue(
              ref.watch(exploreSourceOrganizersProvider),
            ).value;
            final showJoined =
                catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value !=
                null;
            final visibleLiveFilters = showJoined
                ? liveFilters
                : liveFilters.copyWith(joinedOnly: false);
            final notifier = ref.read(exploreFiltersProvider.notifier);
            return ExploreFilterSheet(
              filters: visibleLiveFilters,
              state: ExploreFilterSheetState.from(
                filters: visibleLiveFilters,
                sourceOrganizers: sourceOrganizers ?? const [],
                l10n: sheetContext.l10n,
                viewModel: liveFeedState.value,
                feedLoading: liveFeedState.isLoading,
              ),
              onDistanceFilterSelected: (filter) =>
                  unawaited(_applyDistanceFilter(filter)),
              onToggleJoinedOnly: showJoined ? notifier.toggleJoinedOnly : null,
              onToggleHighRatedOnly: notifier.toggleHighRatedOnly,
              onToggleActivityTag: notifier.toggleActivityTag,
              onToggleArea: notifier.toggleArea,
              onClearFilters: notifier.clear,
              showJoinedOnly: showJoined,
            );
          },
        ),
      ),
    );
  }

  Future<void> _applyDistanceFilter(ExploreDistanceFilter filter) async {
    final failure = await ref
        .read(exploreFiltersProvider.notifier)
        .applyDistanceFilter(filter);
    if (!mounted || failure == null) return;
    _showLocationFailure(failure);
  }

  void _showLocationFailure(DeviceLocationFailure failure) {
    final l10n = context.l10n;
    final canOpenSettings =
        failure == DeviceLocationFailure.servicesDisabled ||
        failure == DeviceLocationFailure.permissionDeniedForever;
    showCatchNotice(
      context,
      switch (failure) {
        DeviceLocationFailure.servicesDisabled =>
          l10n.exploreExploreMapScreenMessageLocationServicesDisabled,
        DeviceLocationFailure.permissionDeniedForever =>
          l10n.exploreExploreMapScreenMessageLocationPermissionDeniedForever,
        _ => l10n.exploreExploreMapScreenMessageLocationUnavailable,
      },
      actionLabel: canOpenSettings
          ? l10n.exploreExploreMapScreenActionOpenSettings
          : null,
      onAction: canOpenSettings
          ? () => unawaited(
              ref.read(deviceLocationProvider.notifier).openRecoverySettings(),
            )
          : null,
    );
  }

  void _scheduleGuestJoinedFilterReset() {
    if (_guestJoinedFilterResetQueued) return;
    _guestJoinedFilterResetQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _guestJoinedFilterResetQueued = false;
      if (!mounted) return;
      final uidData = ref.read(uidProvider).asData;
      if (uidData == null || uidData.value != null) return;
      if (!ref.read(exploreFiltersProvider).joinedOnly) return;
      ref.read(exploreFiltersProvider.notifier).toggleJoinedOnly();
    });
  }

  Map<String, Object?> _crossPathsParameters(ExploreCrossPathsEntry person) {
    final suggestion = person.suggestion;
    return {
      AnalyticsParameters.eventId: person.item.event.id,
      AnalyticsParameters.surface: 'explore',
      AnalyticsParameters.viewerBookingStatus:
          suggestion.event.viewerBookingStatus.name,
      AnalyticsParameters.rankingVersion: suggestion.rankingVersion,
      AnalyticsParameters.reasonCodes: suggestion.reasonCodes
          .map((reason) => reason.wireValue)
          .join(','),
    };
  }

  /// Opens the event a Cross Paths person is going to, attributed to them.
  void _openCrossPathsEvent(
    ExploreCrossPathsEntry person, {
    String source = 'cross_paths',
  }) {
    final item = person.item;
    final suggestion = person.suggestion;
    final analytics = ref.read(appAnalyticsProvider);
    analytics.logEvent(
      AnalyticsEvents.crossPathsEventOpened,
      parameters: _crossPathsParameters(person),
    );
    analytics.logEvent(
      AnalyticsEvents.exploreEventOpened,
      parameters: {
        AnalyticsParameters.eventId: item.event.id,
        AnalyticsParameters.organizerId: item.organizer.id,
        AnalyticsParameters.exploreSource: source,
        AnalyticsParameters.activityKind: item.event.activityKind.name,
        AnalyticsParameters.availabilityStatus: item.availability?.status.name,
      },
    );
    context.pushNamed(
      Routes.eventDetailScreen.name,
      pathParameters: item.event.detailRouteParameters,
      extra: EventDetailRouteExtra(
        initialEvent: item.event,
        attribution: EventDetailAttribution(
          source: EventDetailAttributionSource.crossPaths,
          suggestionToken: suggestion.suggestionToken,
          rankingVersion: suggestion.rankingVersion,
          reasonCodes: suggestion.reasonCodes
              .map((reason) => reason.wireValue)
              .toList(growable: false),
        ),
      ),
    );
  }

  void _openCrossPathsProfile(ExploreCrossPathsEntry person) {
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.crossPathsProfileOpened,
          parameters: _crossPathsParameters(person),
        );
    unawaited(
      showCrossPathsProfilePreview(
        context: context,
        suggestion: person.suggestion,
        event: person.item.event,
        onEventSelected: () =>
            _openCrossPathsEvent(person, source: 'cross_paths_profile'),
        onPlanSelected: (matchId) => context.pushNamed(
          Routes.chatScreen.name,
          pathParameters: {'matchId': matchId},
        ),
      ),
    );
  }

  void _logCrossPathsImpression(ExploreCrossPathsEntry person) {
    if (!_loggedCrossPathsImpressions.add(person.suggestion.suggestionToken)) {
      return;
    }
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.crossPathsImpression,
          parameters: {
            ..._crossPathsParameters(person),
            AnalyticsParameters.position: person.position,
          },
        );
  }
}
