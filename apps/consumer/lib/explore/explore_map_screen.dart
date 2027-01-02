import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/explore/event_map_screen.dart' show EventMap;
import 'package:catch_consumer_app/explore/explore_body.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_location_links.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_detail_route_transition.dart';
import 'package:catch_pages/event/event_price_copy.dart';
import 'package:catch_pages/event_map/event_map_view_model.dart'
    show
        EventMapItem,
        EventMapViewModel,
        ExternalEventMapItem,
        hasEventMapPin,
        hasExternalEventMapPin;
import 'package:catch_pages/event_map/widgets/event_map_card.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Explore on a map: the same events as the feed, as pins.
///
/// A pin picks its event into the sheet at the bottom, with the way to its
/// page and directions to it; an event hosted elsewhere opens its source.
/// The list button and back both return to the feed. The map runs edge to edge
/// under floating controls; a desktop window keeps the bar over the map.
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
  int _overviewRequest = 0;

  /// Why the last distance asked for couldn't be set.
  ({DeviceLocationFailure why, ExploreDistanceFilter asked})? _locationFailure;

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
    final searched = ref.watch(exploreSearchQueryProvider).trim();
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
    String distanceOf(ExploreDistanceFilter filter) =>
        switch (exploreDistanceFilterKm(filter)) {
          final km? => l10n.exploreExploreMapScreenValueDistanceKm(
            distanceKm: km.round(),
          ),
          null => l10n.exploreExploreMapScreenValueAnyDistance,
        };
    final locationLabel = locationLoading
        ? l10n.exploreExploreMapScreenActionLocating
        : l10n.exploreExploreMapScreenActionUseMyLocation;
    final locationSemantics = locationLoading
        ? l10n.exploreExploreMapScreenSemanticsLocating
        : l10n.exploreExploreMapScreenSemanticsUseMyLocation;
    final emptyDistanceKm = ringKm?.round();
    final widerFilter = widerExploreMapDistanceFilter(filters.distanceFilter);
    final widerKm = widerFilter == null
        ? null
        : exploreDistanceFilterKm(widerFilter)?.round();

    final selectedItem = _selectedItem(feed);
    final selectedExternal = _selectedExternal(feed);
    // The picked event on a card: when, what, who and where, and what it
    // costs, then the way to its page and directions to it. An event hosted
    // elsewhere names its source and links out.
    final Widget? card;
    if (_locationFailure case (:final why, :final asked)) {
      card = EventMapCard(
        key: const ValueKey<String>('explore-map-location-failed'),
        title: l10n.exploreMapNoDistancesTitle,
        failure: exploreLocationFailureMessage(l10n, why),
        actions: [
          if (exploreLocationNeedsSettings(why))
            CatchButton(
              label: l10n.exploreExploreMapScreenActionOpenSettings,
              fullWidth: true,
              onPressed: _openLocationSettings,
            )
          else
            CatchButton(
              label: l10n.sharedActionTryAgain,
              fullWidth: true,
              status: locationLoading
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: () => unawaited(_applyDistanceFilter(asked)),
            ),
          CatchButton(
            label: l10n.exploreMapNoDistancesClose,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => setState(() => _locationFailure = null),
          ),
        ],
      );
    } else if (selectedItem != null) {
      final event = selectedItem.event;
      final spots = event.capacityLimit > 0 ? event.spotsRemaining : null;
      final price = eventPriceLabel(
        l10n,
        event,
        quotedPriceInPaise: selectedItem.availability?.quotedPriceInPaise,
      );
      card = EventMapCard(
        key: ValueKey<String>('explore-map-sheet-${event.id}'),
        when: exploreWhenLabel(l10n, event.localStartTime, now),
        title: event.title,
        lines: [
          [
            selectedItem.organizer.name,
            event.locationName,
          ].where((part) => part.trim().isNotEmpty).join(' · '),
          if (spots != null && spots > 0)
            l10n.explorePriceWithPlaces(price: price, count: spots)
          else
            price,
        ],
        actions: [
          CatchButton(
            key: const ValueKey<String>('explore-map-open'),
            label: l10n.exploreMapSeeEvent,
            fullWidth: true,
            onPressed: () => _openEvent(event),
          ),
          CatchButton(
            key: const ValueKey<String>('explore-map-directions'),
            label: l10n.exploreMapDirections,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.directions, size: CatchIconSize.xs),
            fullWidth: true,
            onPressed: () => unawaited(
              ref
                  .read(externalLinkControllerProvider)
                  .openExternal(directionsUriForEvent(event)),
            ),
          ),
        ],
      );
    } else if (selectedExternal != null) {
      final event = selectedExternal.event;
      card = EventMapCard(
        key: ValueKey<String>('explore-map-sheet-external-${event.id}'),
        when: exploreWhenLabel(
          l10n,
          event.localStartTime,
          event.localTime(now),
        ),
        title: event.title,
        lines: [
          l10n.exploreExternalSource(platform: event.platformLabel),
          externalEventPriceLabel(l10n, event),
        ],
        actions: [
          CatchButton(
            key: const ValueKey<String>('explore-map-open'),
            label: l10n.exploreMapOpenSource(platform: event.platformLabel),
            leading: CatchIcon(CatchIcons.openExternal, size: CatchIconSize.xs),
            fullWidth: true,
            onPressed: event.primaryExternalUri == null
                ? null
                : () => _openExternal(event),
          ),
        ],
      );
    } else if (feed?.isEmpty ?? false) {
      card = EventMapCard(
        title: emptyDistanceKm != null
            ? l10n.exploreExploreMapScreenTitleNoEventsWithinDistance(
                distanceKm: emptyDistanceKm,
              )
            : searched.isNotEmpty
            ? l10n.exploreSearchEmptyTitle(query: searched)
            : filters.hasActiveFilters
            ? l10n.exploreExploreMapScreenTitleNoEventsMatchMap
            : l10n.exploreEmptyTitle(city: city.label),
        lines: [
          if (emptyDistanceKm != null)
            l10n.exploreExploreMapScreenMessageTryWiderOrShowCity(
              cityLabel: city.label,
            )
          else if (searched.isNotEmpty)
            l10n.exploreSearchEmptyMessage
          else if (filters.hasActiveFilters)
            l10n.exploreExploreMapScreenMessageChangeFiltersToBringEventsBack
          else
            l10n.exploreEmptyMessage,
        ],
        actions: [
          if (widerFilter != null && widerKm != null)
            CatchButton(
              label: l10n.exploreExploreMapScreenActionExpandToDistance(
                distanceKm: widerKm,
              ),
              fullWidth: true,
              onPressed: () => unawaited(_applyDistanceFilter(widerFilter)),
            ),
          if (emptyDistanceKm != null)
            CatchButton(
              label: l10n.exploreExploreMapScreenActionShowAll,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () =>
                  unawaited(_applyDistanceFilter(ExploreDistanceFilter.any)),
            )
          else if (searched.isNotEmpty)
            CatchButton(
              label: l10n.exploreClearSearch,
              fullWidth: true,
              onPressed: () =>
                  ref.read(exploreSearchQueryProvider.notifier).clear(),
            )
          else if (filters.hasActiveFilters)
            CatchButton(
              label: l10n.exploreExploreScreenLabelClearFilters,
              fullWidth: true,
              onPressed: () =>
                  ref.read(exploreFiltersProvider.notifier).clear(),
            ),
        ],
      );
    } else {
      card = null;
    }

    void backToList() {
      catchTransitionHaptic();
      if (context.canPop()) {
        context.pop();
      } else {
        context.goNamed(Routes.exploreScreen.name);
      }
    }

    final title = l10n.exploreMapTitle(
      when: searched.isNotEmpty
          ? l10n.exploreSearchEventsTitle
          : exploreTimeLabel(l10n, filters.timeFilter),
      city: city.label,
    );
    // Finding the guest starts with the nearest events.
    void useLocation() {
      if (locationLoading) return;
      catchTransitionHaptic();
      unawaited(
        _applyDistanceFilter(
          ringKm == null ? ExploreDistanceFilter.oneKm : filters.distanceFilter,
        ),
      );
    }

    const distanceKey = ValueKey<String>('explore-map-distance');
    final distanceMenu = !hasDeviceLocation
        ? null
        : CatchToolMenu<ExploreDistanceFilter>.floating(
            key: distanceKey,
            icon: CatchIcons.nearMe,
            options: [
              for (final filter in ExploreDistanceFilter.values)
                CatchOption(value: filter, label: distanceOf(filter)),
            ],
            selected: filters.distanceFilter,
            semanticsLabel: l10n.exploreExploreMapScreenSemanticsDistanceValue(
              distance: distanceOf(filters.distanceFilter),
            ),
            onChanged: (filter) => unawaited(_applyDistanceFilter(filter)),
          );
    final wide =
        CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width) ==
        CatchWindowSize.expanded;
    final topBar = CatchTopBar(
      variant: wide ? CatchTopBarVariant.tool : CatchTopBarVariant.subject,
      title: title,
      back: CatchTopBarBack(label: l10n.exploreMapBack, onPressed: backToList),
      button: CatchTopBarAction(
        key: const ValueKey<String>('explore-map-list'),
        icon: CatchIcons.list,
        label: l10n.exploreMapList,
        semanticsLabel: l10n.exploreMapShowList,
        onPressed: backToList,
      ),
    );
    final chromePadding = EdgeInsets.only(
      top: CatchTopBar.floatingExtentOf(context),
      bottom: CatchTabViewportScope.scrollTerminalClearanceOf(
        context,
        extra: CatchSpacing.s4,
      ),
    );
    const sheetInset = EdgeInsets.fromLTRB(
      CatchSpacing.s2,
      CatchSpacing.s4,
      CatchSpacing.s2,
      CatchSpacing.s2,
    );
    final mapRead = catchAsyncStateFromAsyncValue(map).value != null;
    final overlay = wide
        ? Stack(
            children: [
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: Padding(
                  padding: CatchInsets.pageBody.copyWith(
                    top: CatchSpacing.s4,
                    bottom: 0,
                  ),
                  child: !mapRead
                      ? null
                      : distanceMenu ??
                            CatchTooltip(
                              message: locationSemantics,
                              mode: CatchTooltipMode.silent,
                              child: CatchButton.floating(
                                key: distanceKey,
                                icon: CatchIcons.nearMe,
                                label: locationLabel,
                                semanticsLabel: locationSemantics,
                                onPressed: useLocation,
                              ),
                            ),
                ),
              ),
              if (card != null)
                Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: Padding(padding: CatchInsets.content, child: card),
                ),
            ],
          )
        : Stack(
            children: [
              Align(alignment: Alignment.topCenter, child: topBar),
              // Never taller than the space under the top controls: a card with
              // large text scrolls inside it.
              Positioned(
                top: chromePadding.top,
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Nothing to move or measure until there is a map.
                    if (mapRead)
                      Padding(
                        padding: CatchInsets.contentHorizontal,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          spacing: CatchSpacing.s2,
                          children: [
                            CatchIconAction(
                              key: const ValueKey<String>(
                                'explore-map-overview',
                              ),
                              variant: CatchIconActionVariant.float,
                              tooltip: l10n
                                  .eventsEventPinsMapTooltipShowAllEventsAndDistance,
                              onPressed: () =>
                                  setState(() => _overviewRequest += 1),
                              child: CatchIcon(CatchIcons.fitToView),
                            ),
                            // The glyph alone asks for the location; once it is
                            // known the menu names the distance.
                            distanceMenu ??
                                Semantics(
                                  container: true,
                                  button: true,
                                  enabled: true,
                                  label: locationSemantics,
                                  excludeSemantics: true,
                                  onTap: useLocation,
                                  child: CatchIconAction(
                                    key: distanceKey,
                                    variant: CatchIconActionVariant.float,
                                    tooltip: locationLabel,
                                    onPressed: useLocation,
                                    child: CatchIcon(CatchIcons.nearMe),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    // The sheet floats 8 in from the edges; 8 more lines it up
                    // with the controls above it.
                    if (card != null)
                      Flexible(
                        child: SingleChildScrollView(
                          // The map beside it keeps its taps and drags.
                          hitTestBehavior: HitTestBehavior.deferToChild,
                          padding: sheetInset,
                          child: card,
                        ),
                      )
                    else
                      SizedBox(height: chromePadding.bottom),
                  ],
                ),
              ),
            ],
          );
    final body = EventMap(
      enableNetworkTiles: widget.enableNetworkTiles,
      viewModel: map,
      deviceLocation: deviceLocationAsync,
      distanceRingRadiusKm: ringKm,
      showOverviewControl: wide,
      overviewRequest: _overviewRequest,
      chromePadding: wide ? EdgeInsets.zero : chromePadding,
      selectedEventId: _selectedId,
      overlay: overlay,
      onRetry: () => ref.retryFailedReads(
        feedState.error,
        composition: exploreFeedViewModelProvider,
      ),
      onEventSelected: (event) => _select(event.id),
      onExternalEventSelected: (event) => _select('external:${event.id}'),
      onSelectionCleared: () => _select(null),
    );
    return CatchRoot(
      child: CatchScreen.fullBleed(
        key: const ValueKey<String>('explore-map-screen'),
        body: wide
            ? Column(
                children: [
                  topBar,
                  Expanded(child: body),
                ],
              )
            : body,
      ),
    );
  }

  Future<void> _applyDistanceFilter(ExploreDistanceFilter filter) async {
    final failure = await ref
        .read(exploreFiltersProvider.notifier)
        .applyDistanceFilter(filter);
    if (!mounted) return;
    setState(
      () => _locationFailure = failure == null
          ? null
          : (why: failure, asked: filter),
    );
  }

  void _openLocationSettings() {
    unawaited(ref.read(deviceLocationProvider.notifier).openRecoverySettings());
    setState(() => _locationFailure = null);
  }

  void _select(String? id) {
    if (_selectedId == id && _locationFailure == null) return;
    catchSelectionHaptic();
    setState(() {
      _selectedId = id;
      _locationFailure = null;
    });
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
