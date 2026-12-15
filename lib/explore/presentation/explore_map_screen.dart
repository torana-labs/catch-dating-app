import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/event_location_links.dart';
import 'package:catch_dating_app/contexts/events/domain/external_event.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/events/events.dart'
    show
        EventMap,
        EventMapItem,
        EventMapViewModel,
        ExternalEventMapItem,
        hasEventMapPin,
        hasExternalEventMapPin;
import 'package:catch_dating_app/explore/presentation/explore_body.dart';
import 'package:catch_dating_app/explore/presentation/explore_feed_providers.dart';
import 'package:catch_dating_app/explore/presentation/explore_feed_view_model.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_dating_app/pages/event/event_detail_route_transition.dart';
import 'package:catch_dating_app/pages/event/event_price_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Explore on a map: the same events as the feed, as pins.
///
/// A pin picks its event into the sheet at the bottom, with the way to its
/// page and directions to it; an event hosted elsewhere opens its source.
/// The list button and back both return to the feed.
class ExploreMapScreen extends ConsumerStatefulWidget {
  const ExploreMapScreen({
    super.key,
    // Tests, captures, and Widgetbook may opt into the deterministic fixture.
    this.enableNetworkTiles = true,
    this.initialSelectedEventId,
    this.now,
  });

  final bool enableNetworkTiles;
  final String? initialSelectedEventId;

  /// A fixed clock for previews and tests; null follows the feed's clock.
  final DateTime? now;

  @override
  ConsumerState<ExploreMapScreen> createState() => _ExploreMapScreenState();
}

class _ExploreMapScreenState extends ConsumerState<ExploreMapScreen> {
  String? _selectedId;
  String? _lastViewerCacheKey;
  String? _lastMarketId;
  AsyncValue<EventMapViewModel>? _lastMap;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialSelectedEventId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final DateTime now =
        widget.now ?? ref.watch(exploreDiscoveryReferenceNowProvider);
    final viewerCacheKey = exploreMapViewerCacheKey(ref.watch(uidProvider));
    final city = ref.watch(selectedExploreCityProvider);
    final filters = ref.watch(exploreFiltersProvider);
    // A new viewer or city starts the map over rather than showing stale pins.
    if (_lastViewerCacheKey != viewerCacheKey ||
        _lastMarketId != city.effectiveMarketId) {
      _lastViewerCacheKey = viewerCacheKey;
      _lastMarketId = city.effectiveMarketId;
      _lastMap = null;
    }
    final feedAsync = ref.watch(exploreFeedViewModelProvider);
    final feedState = catchAsyncStateFromAsyncValue(feedAsync);
    final feed = feedState.value;
    if (feed != null) _lastMap = AsyncData(exploreMapViewModelFromFeed(feed));
    final map = feedState.isLoading
        ? _lastMap ?? const AsyncLoading<EventMapViewModel>()
        : feedAsync.whenData(exploreMapViewModelFromFeed);

    // The distance control and ring drive the shared Explore distance
    // filter; without a location the control asks for one first.
    final deviceLocationAsync = ref.watch(deviceLocationProvider);
    final deviceLocationState = catchAsyncStateFromAsyncValue(
      deviceLocationAsync,
    );
    final hasDeviceLocation = deviceLocationState.value != null;
    final locationLoading = deviceLocationState.isLoading;
    final ringKm = exploreDistanceFilterKm(filters.distanceFilter);
    final distanceValue = ringKm == null
        ? l10n.exploreExploreMapScreenValueAnyDistance
        : l10n.exploreExploreMapScreenValueDistanceKm(
            distanceKm: ringKm.round(),
          );
    final distanceLabel = locationLoading
        ? l10n.exploreExploreMapScreenActionLocating
        : hasDeviceLocation
        ? l10n.exploreExploreMapScreenLabelDistance
        : l10n.exploreExploreMapScreenActionUseMyLocation;
    final distanceSemantics = locationLoading
        ? l10n.exploreExploreMapScreenSemanticsLocating
        : hasDeviceLocation
        ? l10n.exploreExploreMapScreenSemanticsDistanceValue(
            distance: distanceValue,
          )
        : l10n.exploreExploreMapScreenSemanticsUseMyLocation;
    final emptyDistanceKm = ringKm?.round();
    final widerFilter = widerExploreMapDistanceFilter(filters.distanceFilter);
    final widerKm = widerFilter == null
        ? null
        : exploreDistanceFilterKm(widerFilter)?.round();

    final selectedItem = _selectedItem(feed);
    final selectedExternal = _selectedExternal(feed);
    final Widget? sheet = selectedItem != null
        ? _EventSheet(
            key: ValueKey<String>('explore-map-sheet-${selectedItem.event.id}'),
            item: selectedItem,
            onOpen: () => _openEvent(selectedItem.event),
            onDirections: () => unawaited(
              ref
                  .read(externalLinkControllerProvider)
                  .openExternal(directionsUriForEvent(selectedItem.event)),
            ),
          )
        : selectedExternal != null
        ? _ExternalSheet(
            key: ValueKey<String>(
              'explore-map-sheet-external-${selectedExternal.event.id}',
            ),
            event: selectedExternal.event,
            now: now,
            onOpen: () => _openExternal(selectedExternal.event),
          )
        : null;

    void backToList() {
      catchTransitionHaptic();
      if (context.canPop()) {
        context.pop();
      } else {
        context.goNamed(Routes.exploreScreen.name);
      }
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('explore-map-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.exploreMapTitle(
            when: switch (filters.timeFilter) {
              ExploreTimeFilter.tonight =>
                l10n.exploreExploreFilterRailLabelTonight,
              ExploreTimeFilter.thisWeek =>
                l10n.exploreExploreFilterRailLabelThisWeek,
              ExploreTimeFilter.nextWeek => l10n.exploreTimeNextWeek,
            },
            city: city.label,
          ),
          back: CatchTopBarBack(
            label: l10n.exploreMapBack,
            onPressed: backToList,
          ),
          actions: [
            CatchIconAction.toolbar(
              key: const ValueKey<String>('explore-map-list'),
              icon: CatchIcons.list,
              tooltip: l10n.exploreMapShowList,
              onPressed: backToList,
            ),
          ],
        ),
        bodyScrolls: false,
        body: EventMap(
          enableNetworkTiles: widget.enableNetworkTiles,
          viewModel: map,
          deviceLocation: deviceLocationAsync,
          distanceRingRadiusKm: ringKm,
          distanceRingLabel: ringKm == null
              ? null
              : l10n.exploreExploreMapScreenLabelWithinDistance(
                  distanceKm: ringKm.round(),
                ),
          distanceRingSemanticHint:
              l10n.exploreExploreMapScreenHintChangeDistance,
          onDistanceRingTapped: () => unawaited(_cycleDistance()),
          showOverviewControl: true,
          preserveCanvasWhenEmpty: true,
          selectedEventId: _selectedId,
          // The distance control floats over the map, under the top bar, as
          // it did before the redraw; the board's top bar keeps only the
          // list button so the title stays whole.
          overlay: Stack(
            children: [
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: Padding(
                  padding: CatchInsets.pageBody.copyWith(
                    top: CatchSpacing.s4,
                    bottom: 0,
                  ),
                  child: CatchButton.floating(
                    key: const ValueKey<String>('explore-map-distance'),
                    icon: CatchIcons.nearMe,
                    label: distanceLabel,
                    value: hasDeviceLocation ? distanceValue : null,
                    semanticsLabel: distanceSemantics,
                    onPressed: () {
                      if (!locationLoading) unawaited(_cycleDistance());
                    },
                  ),
                ),
              ),
              if (feed?.isEmpty == true)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: CatchEmptyState(
                    surface: true,
                    variant: CatchEmptyStateVariant.inline,
                    icon: emptyDistanceKm != null
                        ? CatchIcons.nearMe
                        : CatchIcons.map,
                    title: emptyDistanceKm != null
                        ? l10n.exploreExploreMapScreenTitleNoEventsWithinDistance(
                            distanceKm: emptyDistanceKm,
                          )
                        : filters.hasActiveFilters
                        ? l10n.exploreExploreMapScreenTitleNoEventsMatchMap
                        : l10n.exploreEmptyTitle(city: city.label),
                    message: emptyDistanceKm != null
                        ? l10n.exploreExploreMapScreenMessageTryWiderOrShowCity(
                            cityLabel: city.label,
                          )
                        : filters.hasActiveFilters
                        ? l10n.exploreExploreMapScreenMessageChangeFiltersToBringEventsBack
                        : l10n.exploreEmptyMessage,
                    actions: [
                      if (widerFilter != null && widerKm != null)
                        CatchButton(
                          label: l10n
                              .exploreExploreMapScreenActionExpandToDistance(
                                distanceKm: widerKm,
                              ),
                          size: CatchButtonSize.md,
                          onPressed: () =>
                              unawaited(_applyDistanceFilter(widerFilter)),
                        ),
                      if (emptyDistanceKm != null)
                        CatchButton(
                          label: l10n.exploreExploreMapScreenActionShowAll,
                          size: CatchButtonSize.md,
                          variant: CatchButtonVariant.secondary,
                          onPressed: () => unawaited(
                            _applyDistanceFilter(ExploreDistanceFilter.any),
                          ),
                        )
                      else if (filters.hasActiveFilters)
                        CatchButton(
                          label: l10n.exploreExploreScreenLabelClearFilters,
                          size: CatchButtonSize.md,
                          onPressed: () =>
                              ref.read(exploreFiltersProvider.notifier).clear(),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          onRetry: () => ref.retryFailedReads(
            feedState.error,
            composition: exploreFeedViewModelProvider,
          ),
          onEventSelected: (event) => _select(event.id),
          onExternalEventSelected: (event) => _select('external:${event.id}'),
          onSelectionCleared: () => _select(null),
        ),
        overlay: sheet,
      ),
    );
  }

  Future<void> _cycleDistance() async {
    catchTransitionHaptic();
    final current = ref.read(exploreFiltersProvider).distanceFilter;
    await _applyDistanceFilter(nextExploreMapDistanceFilter(current));
  }

  Future<void> _applyDistanceFilter(ExploreDistanceFilter filter) async {
    final failure = await ref
        .read(exploreFiltersProvider.notifier)
        .applyDistanceFilter(filter);
    if (!mounted || failure == null) return;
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

  void _select(String? id) {
    if (_selectedId == id) return;
    catchSelectionHaptic();
    setState(() => _selectedId = id);
  }

  ExploreEventItem? _selectedItem(ExploreFeedViewModel? feed) {
    final id = _selectedId;
    if (id == null || feed == null) return null;
    for (final item in feed.items) {
      if (item.event.id == id && hasEventMapPin(item.event)) return item;
    }
    return null;
  }

  ExploreExternalEventItem? _selectedExternal(ExploreFeedViewModel? feed) {
    final id = _selectedId;
    if (id == null || feed == null) return null;
    for (final item in feed.externalItems) {
      if ('external:${item.event.id}' == id) return item;
    }
    return null;
  }

  void _openEvent(Event event) {
    catchSelectionHaptic();
    context.pushNamed(
      Routes.eventDetailScreen.name,
      pathParameters: event.detailRouteParameters,
      extra: EventDetailRouteExtra(initialEvent: event),
    );
  }

  void _openExternal(ExternalEvent event) {
    final uri = event.primaryExternalUri;
    if (uri == null) return;
    unawaited(ref.read(externalLinkControllerProvider).openExternal(uri));
  }
}

/// The picked Catch event: its date, title, organiser and place, the time,
/// price and places left, then the way to its page and directions.
class _EventSheet extends StatelessWidget {
  const _EventSheet({
    super.key,
    required this.item,
    required this.onOpen,
    required this.onDirections,
  });

  final ExploreEventItem item;
  final VoidCallback onOpen;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = item.event;
    final start = event.localStartTime;
    final spots = event.capacityLimit > 0 ? event.spotsRemaining : null;
    return CatchSheet.contained(
      scrim: false,
      footer: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        equal: true,
        children: [
          CatchButton(
            key: const ValueKey<String>('explore-map-open'),
            label: l10n.exploreMapSeeEvent,
            fullWidth: true,
            onPressed: onOpen,
          ),
          CatchButton(
            key: const ValueKey<String>('explore-map-directions'),
            label: l10n.exploreMapDirections,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.directions, size: CatchIconSize.xs),
            fullWidth: true,
            onPressed: onDirections,
          ),
        ],
      ),
      child: CatchIndexRow(
        title: event.title,
        titleMaxLines: 2,
        subtitle: [
          item.organizer.name,
          event.locationName,
        ].where((part) => part.trim().isNotEmpty).join(' · '),
        meta: [
          EventFormatters.time(start),
          eventPriceLabel(
            l10n,
            event,
            quotedPriceInPaise: item.availability?.quotedPriceInPaise,
          ),
          if (spots != null && spots > 0)
            l10n.exploreMapPlacesLeft(count: spots),
        ].join(' · '),
        date: CatchIndexRowDate(
          day: EventFormatters.shortWeekday(start),
          date: '${start.day}',
          format: catchFormatForActivity(event.activityKind),
        ),
        onTap: onOpen,
      ),
    );
  }
}

/// The picked event hosted elsewhere: its source and a link out.
class _ExternalSheet extends StatelessWidget {
  const _ExternalSheet({
    super.key,
    required this.event,
    required this.now,
    required this.onOpen,
  });

  final ExternalEvent event;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final start = event.startTime;
    return CatchSheet.contained(
      scrim: false,
      footer: CatchButton(
        key: const ValueKey<String>('explore-map-open'),
        label: l10n.exploreMapOpenSource(platform: event.platformLabel),
        leading: CatchIcon(CatchIcons.openExternal, size: CatchIconSize.xs),
        fullWidth: true,
        onPressed: event.primaryExternalUri == null ? null : onOpen,
      ),
      child: CatchIndexRow(
        title: event.title,
        titleMaxLines: 2,
        subtitle: l10n.exploreExternalSource(platform: event.platformLabel),
        meta: [
          exploreWhenLabel(l10n, start, now),
          externalEventPriceLabel(l10n, event),
        ].join(' · '),
        date: CatchIndexRowDate(
          day: EventFormatters.shortWeekday(start),
          date: '${start.day}',
          format: catchFormatForActivity(event.activityKind),
        ),
        onTap: null,
      ),
    );
  }
}

/// The session the map's pins belong to; a change of viewer drops them.
@visibleForTesting
String exploreMapViewerCacheKey(AsyncValue<String?> uidAsync) {
  final uidState = catchAsyncStateFromAsyncValue(uidAsync);
  if (!uidState.hasData) return 'auth-resolving';
  return uidState.value == null ? 'guest' : 'viewer:${uidState.value}';
}

/// Builds the [EventMapViewModel] (pins + ordering) from the Explore feed.
EventMapViewModel exploreMapViewModelFromFeed(ExploreFeedViewModel feed) {
  final events = feed.items.map((item) => item.event).toList(growable: false);
  final items = [
    for (final item in feed.items)
      if (hasEventMapPin(item.event))
        EventMapItem(
          event: item.event,
          status: item.status,
          organizerName: item.organizer.name,
        ),
  ]..sort((a, b) => a.event.startTime.compareTo(b.event.startTime));
  final externalPinnedItems = [
    for (final item in feed.externalItems)
      if (hasExternalEventMapPin(item.event))
        ExternalEventMapItem(event: item.event),
  ]..sort((a, b) => a.event.startTime.compareTo(b.event.startTime));

  return EventMapViewModel(
    events: List.unmodifiable(events),
    pinnedEvents: List.unmodifiable(items.map((item) => item.event)),
    items: List.unmodifiable(items),
    pinnedItems: List.unmodifiable(items),
    externalPinnedItems: List.unmodifiable(externalPinnedItems),
  );
}

@visibleForTesting
ExploreDistanceFilter nextExploreMapDistanceFilter(
  ExploreDistanceFilter current,
) {
  return switch (current) {
    ExploreDistanceFilter.any => ExploreDistanceFilter.oneKm,
    ExploreDistanceFilter.oneKm => ExploreDistanceFilter.threeKm,
    ExploreDistanceFilter.threeKm => ExploreDistanceFilter.fiveKm,
    ExploreDistanceFilter.fiveKm => ExploreDistanceFilter.tenKm,
    ExploreDistanceFilter.tenKm => ExploreDistanceFilter.any,
  };
}

@visibleForTesting
ExploreDistanceFilter? widerExploreMapDistanceFilter(
  ExploreDistanceFilter current,
) {
  return switch (current) {
    ExploreDistanceFilter.oneKm => ExploreDistanceFilter.threeKm,
    ExploreDistanceFilter.threeKm => ExploreDistanceFilter.fiveKm,
    ExploreDistanceFilter.fiveKm => ExploreDistanceFilter.tenKm,
    ExploreDistanceFilter.any || ExploreDistanceFilter.tenKm => null,
  };
}
