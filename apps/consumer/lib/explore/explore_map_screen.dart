import 'dart:async';
import 'dart:math' as math;

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/explore/event_map_screen.dart' show EventMap;
import 'package:catch_consumer_app/explore/explore_body.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_location_links.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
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
import 'package:catch_pages/event_map/widgets/map_overlay_top_bar.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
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
    // The picked Catch event: its date, title, organiser and place, the
    // time, price and places left, then the way to its page and directions.
    // An event hosted elsewhere names its source and links out.
    final Widget? sheet;
    if (selectedItem != null) {
      final event = selectedItem.event;
      final start = event.localStartTime;
      final spots = event.capacityLimit > 0 ? event.spotsRemaining : null;
      sheet = CatchSheet.contained(
        key: ValueKey<String>('explore-map-sheet-${event.id}'),
        scrim: false,
        overMap: true,
        // Side by side while both labels fit in half the card; a narrow phone
        // or large text stacks them.
        footer: CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          equal: true,
          minShare: math.max(
            CatchButton.minimumLabelWidth(context, l10n.exploreMapSeeEvent),
            CatchButton.minimumLabelWidth(context, l10n.exploreMapDirections) +
                CatchIconSize.xs +
                CatchSpacing.micro6,
          ),
          children: [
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
        ),
        child: CatchIndexRow(
          title: event.title,
          titleMaxLines: 2,
          subtitle: [
            selectedItem.organizer.name,
            event.locationName,
          ].where((part) => part.trim().isNotEmpty).join(' · '),
          meta: [
            EventFormatters.time(start),
            eventPriceLabel(
              l10n,
              event,
              quotedPriceInPaise: selectedItem.availability?.quotedPriceInPaise,
            ),
            if (spots != null && spots > 0)
              l10n.exploreMapPlacesLeft(count: spots),
          ].join(' · '),
          date: CatchIndexRowDate(
            day: EventFormatters.shortWeekday(start),
            date: '${start.day}',
            format: catchFormatForActivity(event.activityKind),
          ),
          onTap: () => _openEvent(event),
          end: const CatchRowEnd.opens(),
        ),
      );
    } else if (selectedExternal != null) {
      final event = selectedExternal.event;
      final start = event.startTime;
      sheet = CatchSheet.contained(
        key: ValueKey<String>('explore-map-sheet-external-${event.id}'),
        scrim: false,
        overMap: true,
        footer: CatchButton(
          key: const ValueKey<String>('explore-map-open'),
          label: l10n.exploreMapOpenSource(platform: event.platformLabel),
          leading: CatchIcon(CatchIcons.openExternal, size: CatchIconSize.xs),
          fullWidth: true,
          onPressed: event.primaryExternalUri == null
              ? null
              : () => _openExternal(event),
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
          end: const CatchRowEnd.none(),
        ),
      );
    } else {
      sheet = null;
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
      when: switch (filters.timeFilter) {
        ExploreTimeFilter.tonight => l10n.exploreExploreFilterRailLabelTonight,
        ExploreTimeFilter.thisWeek =>
          l10n.exploreExploreFilterRailLabelThisWeek,
        ExploreTimeFilter.nextWeek => l10n.exploreTimeNextWeek,
        ExploreTimeFilter.everyDate =>
          l10n.emptyExploreOnATabletTheWeeksRowAction,
      },
      city: city.label,
    );
    void changeDistance() {
      if (!locationLoading) unawaited(_cycleDistance());
    }

    const distanceKey = ValueKey<String>('explore-map-distance');
    final distancePill = CatchTooltip(
      message: distanceSemantics,
      mode: CatchTooltipMode.silent,
      child: CatchButton.floating(
        key: distanceKey,
        icon: CatchIcons.nearMe,
        // A set distance speaks for itself; "Any" alone does not.
        label: hasDeviceLocation && !locationLoading && ringKm != null
            ? distanceValue
            : distanceLabel,
        value: hasDeviceLocation && ringKm == null ? distanceValue : null,
        semanticsLabel: distanceSemantics,
        onPressed: changeDistance,
      ),
    );
    // Nothing to pin: a card over the map says why, and offers the way out.
    final timeFilter = filters.timeFilter;
    final narrowed =
        filters.format != null ||
        activeExploreFilterCount(
              filters.copyWith(timeFilter: defaultExploreTimeFilter),
            ) >
            0;
    final query = ref.watch(exploreSearchQueryProvider).trim();
    final emptyReason = feed == null || !feed.isEmpty || feed.searchPending
        ? null
        : query.isNotEmpty
        ? CatchEmptyReason.noMatch(
            title: l10n.emptyExploreSearchWithNoMatchTitle(search: query),
            clear: CatchEmptyAction(
              key: const ValueKey<String>('explore-map-clear-search'),
              label: l10n.exploreClearSearch,
              onPressed: () =>
                  ref.read(exploreSearchQueryProvider.notifier).setQuery(''),
            ),
          )
        : emptyDistanceKm != null
        ? CatchEmptyReason.noMatch(
            title: l10n.emptyMapNothingInRangeTitle(distance: distanceValue),
            clear: widerFilter != null && widerKm != null
                ? CatchEmptyAction(
                    key: const ValueKey<String>('explore-map-widen'),
                    label: l10n.emptyMapNothingInRangeAction(
                      distance: l10n.exploreExploreMapScreenValueDistanceKm(
                        distanceKm: widerKm,
                      ),
                    ),
                    onPressed: () =>
                        unawaited(_applyDistanceFilter(widerFilter)),
                  )
                : CatchEmptyAction(
                    key: const ValueKey<String>('explore-map-any-distance'),
                    label: l10n.exploreExploreMapScreenActionShowAll,
                    onPressed: () => unawaited(
                      _applyDistanceFilter(ExploreDistanceFilter.any),
                    ),
                  ),
          )
        : narrowed
        ? CatchEmptyReason.noMatch(
            title: l10n.emptyExploreFiltersWithNoMatchTitle,
            clear: CatchEmptyAction(
              key: const ValueKey<String>('explore-map-clear'),
              label: l10n.exploreExploreScreenLabelClear,
              onPressed: () =>
                  ref.read(exploreFiltersProvider.notifier).clear(),
            ),
          )
        : timeFilter == ExploreTimeFilter.everyDate
        ? CatchEmptyReason.fillsItself(
            title: l10n.emptyExploreNothingInTheCityTitle(city: city.label),
          )
        : CatchEmptyReason.noMatch(
            title: l10n.emptyExploreNothingInTheCityTitle(city: city.label),
            clear: CatchEmptyAction(
              key: const ValueKey<String>('explore-map-every-date'),
              label: l10n.emptyExploreOnATabletTheWeeksRowAction,
              onPressed: () => ref
                  .read(exploreFiltersProvider.notifier)
                  .setTimeFilter(ExploreTimeFilter.everyDate),
            ),
          );
    final emptyState = emptyReason == null
        ? null
        : CatchSheet.contained(
            key: const ValueKey<String>('explore-map-empty'),
            scrim: false,
            overMap: true,
            // The card is the box already, so the words and the way out sit
            // straight on it.
            child: CatchStack(
              direction: CatchStackDirection.row,
              align: CatchStackAlign.center,
              children: [
                Expanded(child: CatchText(emptyReason.title)),
                if (catchEmptyWords(emptyReason).action case final action?)
                  CatchButton(
                    key: action.key,
                    label: action.label,
                    size: CatchButtonSize.sm,
                    variant: CatchButtonVariant.secondary,
                    onPressed: action.onPressed,
                  ),
              ],
            ),
          );

    const listKey = ValueKey<String>('explore-map-list');
    final wide =
        CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width) ==
        CatchWindowSize.expanded;
    final chromePadding = EdgeInsets.only(
      top: MapOverlayTopBar.coveredExtentOf(context),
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
                  child: distancePill,
                ),
              ),
              if (emptyState != null)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CatchLayout.noticeMaxWidth,
                    ),
                    child: emptyState,
                  ),
                ),
            ],
          )
        : Stack(
            children: [
              MapOverlayTopBar(
                title: title,
                backLabel: l10n.exploreMapBack,
                onBack: backToList,
                trailing: CatchTooltip(
                  message: l10n.exploreMapShowList,
                  mode: CatchTooltipMode.silent,
                  child: CatchButton.floating(
                    key: listKey,
                    icon: CatchIcons.list,
                    // Borrowed from Host's stay planner until Explore has its
                    // own key: another task holds the strings file.
                    label: l10n.hostProgramLodgingList,
                    semanticsLabel: l10n.exploreMapShowList,
                    onPressed: backToList,
                  ),
                ),
              ),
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
                    Padding(
                      padding: CatchInsets.contentHorizontal,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        spacing: CatchSpacing.s2,
                        children: [
                          if (catchAsyncStateFromAsyncValue(map).value != null)
                            CatchIconAction(
                              key: const ValueKey<String>(
                                'explore-map-overview',
                              ),
                              variant: CatchIconActionVariant.float,
                              borderRadius: CatchRadius.pill,
                              tooltip: l10n
                                  .eventsEventPinsMapTooltipShowAllEventsAndDistance,
                              onPressed: () =>
                                  setState(() => _overviewRequest += 1),
                              child: CatchIcon(CatchIcons.fitToView),
                            ),
                          // The glyph alone asks for the location; once it is
                          // known the pill always shows the distance a tap
                          // changes.
                          if (hasDeviceLocation)
                            distancePill
                          else
                            Semantics(
                              container: true,
                              button: true,
                              enabled: true,
                              label: distanceSemantics,
                              excludeSemantics: true,
                              onTap: changeDistance,
                              child: CatchIconAction(
                                key: distanceKey,
                                variant: CatchIconActionVariant.float,
                                borderRadius: CatchRadius.pill,
                                tooltip: distanceLabel,
                                onPressed: changeDistance,
                                child: CatchIcon(CatchIcons.nearMe),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // The sheet floats 8 in from the edges; 8 more lines it up
                    // with the controls above it.
                    if (sheet ?? emptyState case final card?)
                      Flexible(
                        child: SingleChildScrollView(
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
      distanceRingLabel: ringKm == null
          ? null
          : l10n.exploreExploreMapScreenLabelWithinDistance(
              distanceKm: ringKm.round(),
            ),
      distanceRingSemanticHint: l10n.exploreExploreMapScreenHintChangeDistance,
      onDistanceRingTapped: () => unawaited(_cycleDistance()),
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
                  CatchTopBar(
                    variant: CatchTopBarVariant.tool,
                    title: title,
                    back: CatchTopBarBack(
                      label: l10n.exploreMapBack,
                      onPressed: backToList,
                    ),
                    actions: [
                      CatchIconAction.toolbar(
                        key: listKey,
                        icon: CatchIcons.list,
                        tooltip: l10n.exploreMapShowList,
                        onPressed: backToList,
                      ),
                    ],
                  ),
                  Expanded(child: body),
                ],
              )
            : body,
        // On a phone the card sits in the column under the map's controls.
        overlay: wide ? sheet : null,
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
