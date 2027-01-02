// architecture: provider-free
import 'package:catch_consumer_app/cross_paths/cross_paths_explore_card.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_organizer_display_state.dart';
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/sentence_start.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_price_copy.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/distance_formatter.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How many organisers show before "Show all".
const int exploreOrganizerPreviewCount = 3;

/// Explore in board order: the search field (in the top bar on expanded
/// windows), the format chips, then the week. Compact and medium windows
/// group it into Tonight, This weekend and Coming up; expanded windows add
/// the time chips and lay the whole window out as rows of cards. Organisers
/// near the viewer close the feed.
class ExploreBody extends StatefulWidget {
  const ExploreBody({
    super.key,
    required this.state,
    required this.now,
    required this.onQueryChanged,
    required this.filterCount,
    required this.onFilter,
    required this.onFormatSelected,
    required this.onOpenEntry,
    required this.onOpenOrganizer,
    required this.onFollow,
    required this.onLoadMore,
    required this.onChangeCity,
    required this.filterActions,
    this.onOpenPersonEvent,
    this.onOpenPerson,
    this.onPersonSeen,
    this.onOpenRecommendation,
    this.failures = const ExploreFailures(),
    this.onOpenLocationSettings,
    required this.onRetry,
  });

  final ExploreState state;

  /// Reads the events again after they failed to load.
  final VoidCallback onRetry;

  /// The clock "Tonight" and day names read from.
  final DateTime now;
  final ValueChanged<String> onQueryChanged;

  /// How many filters are on, for the Filter button in the search field.
  final int filterCount;

  /// Opens the filter sheet, from the search field.
  final VoidCallback onFilter;
  final ValueChanged<CatchFormat?> onFormatSelected;
  final ValueChanged<ExploreEntry> onOpenEntry;
  final ValueChanged<ExploreOrganizerEntry> onOpenOrganizer;
  final ValueChanged<ExploreOrganizerEntry> onFollow;
  final VoidCallback onLoadMore;

  /// Opens the city picker; null while the city list is unavailable.
  final VoidCallback? onChangeCity;

  /// What the applied-filter chips and the empty state's clear action do.
  final ExploreFilterActions filterActions;

  /// Cross Paths: the person's event, their profile preview, and the first
  /// time their card shows.
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPersonEvent;
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPerson;
  final ValueChanged<ExploreCrossPathsEntry>? onPersonSeen;

  /// Opens an event from the "For you" rail.
  final ValueChanged<ExploreEventRecommendation>? onOpenRecommendation;
  final ExploreFailures failures;

  /// Where [ExploreFailures.location] can be put right.
  final VoidCallback? onOpenLocationSettings;

  @override
  State<ExploreBody> createState() => _ExploreBodyState();
}

class _ExploreBodyState extends State<ExploreBody> {
  /// Whether "Show all" has opened the whole organiser list.
  bool _allOrganizers = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final body = widget;
    final state = body.state;
    final filterActions = body.filterActions;
    final size = CatchRootScope.sizeClassOf(context);
    final expanded = size == CatchWindowSize.expanded;
    final compact = size == CatchWindowSize.compact;
    final forYou = expanded ? state.allForYou : state.forYou;
    // A wide window lists one group, without the picks over it.
    final picked = {
      for (final pick in forYou ?? const <ExploreEventRecommendation>[])
        pick.event.id,
    };
    final listed = [
      for (final entry in state.entries)
        if (!expanded || !picked.contains(entry.id)) entry,
    ];
    // A search finds events on any day, so its list names no days.
    final windowTitle = state.searching
        ? l10n.exploreSearchEventsTitle
        : l10n.exploreWindowTitle(
            when: exploreTimeLabel(l10n, state.filters.timeFilter),
            city: state.city.label,
            count: listed.length,
          );
    // A format is a filter too: the city may have other things on.
    final filtered = state.filters.hasActiveFilters;
    // A wide window shows the days as chips of their own, and a search finds
    // events on any day.
    final applied = expanded || state.searching
        ? state.filters.copyWith(timeFilter: defaultExploreTimeFilter)
        : state.filters;
    final windowEmpty = state.searching
        ? l10n.exploreSearchEmptyMessage
        : filtered
        ? l10n.exploreExploreMapScreenMessageChangeFiltersToBringEventsBack
        : l10n.exploreEmptyMessage;
    final formatChips = [
      for (final option in exploreFormatOptions)
        CatchChip.selectable(
          key: ValueKey<String>('explore-format-${option?.name ?? 'all'}'),
          label: exploreFormatLabel(l10n, option),
          selected: state.format == option,
          dot: option,
          onChanged: (_) => body.onFormatSelected(option),
        ),
    ];
    final formats = CatchRail(
      label: l10n.exploreFormatsLabel,
      wrap: expanded ? CatchRailMode.always : CatchRailMode.never,
      children: formatChips,
    );
    // Cross Paths people beside the events they are going to: two across on
    // a wide window, stacked otherwise.
    final people = CatchSection(
      key: const ValueKey<String>('explore-people'),
      dividers: CatchSectionPlacement.spaced,
      columns: expanded ? 2 : null,
      children: [
        for (final person in state.people)
          CrossPathsExploreCard(
            key: ValueKey<String>(
              'explore-person-${person.suggestion.suggestionToken}',
            ),
            suggestion: person.suggestion,
            event: person.item.event,
            onProfileSelected: body.onOpenPerson == null
                ? null
                : () => body.onOpenPerson!(person),
            onEventSelected: body.onOpenPersonEvent == null
                ? null
                : () => body.onOpenPersonEvent!(person),
            onImpression: body.onPersonSeen == null
                ? null
                : () => body.onPersonSeen!(person),
          ),
      ],
    );
    // The editorial rails: events picked for the viewer, then Cross Paths
    // people, after the first group of the feed.
    final editorial = [
      if (forYou != null)
        CatchSection(
          key: const ValueKey<String>('explore-for-you'),
          title: l10n.exploreRecommendationsTitleForYou,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchRail(
              label: l10n.exploreRecommendationsTitleForYou,
              wrap: compact ? CatchRailMode.never : CatchRailMode.always,
              itemWidth: CatchLayout.recommendationRailItemMinWidth,
              children: [
                for (final recommendation in forYou)
                  CatchEventCard(
                    key: ValueKey<String>(
                      'explore-for-you-${recommendation.event.id}',
                    ),
                    variant: CatchEventCardVariant.compact,
                    title: recommendation.event.title,
                    format: catchFormatForActivity(
                      recommendation.event.activityKind,
                    ),
                    formatLabel: recommendation.event.eventFormat.label,
                    when: exploreWhenLabel(
                      l10n,
                      recommendation.event.localStartTime,
                      body.now,
                    ),
                    place: _joined([
                      recommendation.organizerName,
                      recommendation.event.locationName,
                    ]),
                    price: _forYouPrice(l10n, recommendation.event),
                    flag: _reasonLabel(l10n, recommendation.reason),
                    imageUrl: _forYouPhoto(recommendation.event),
                    onTap: body.onOpenRecommendation == null
                        ? null
                        : () => body.onOpenRecommendation!(recommendation),
                  ),
              ],
            ),
          ],
        ),
      if (state.people.isNotEmpty) people,
    ];
    final organizers = state.organizers;
    final shownOrganizers = _allOrganizers
        ? organizers
        : organizers.take(exploreOrganizerPreviewCount).toList();
    final moreFailure = body.failures.more;
    final more = !state.hasMore
        ? null
        : CatchSectionMore(
            key: const ValueKey<String>('explore-load-more'),
            label: moreFailure == null
                ? l10n.exploreLoadMore
                : l10n.sharedActionTryAgain,
            status: state.isLoadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            error: moreFailure == null
                ? null
                : appErrorMessage(
                    moreFailure,
                    l10n: l10n,
                    context: AppErrorContext.explore,
                  ),
            onPressed: body.onLoadMore,
          );
    void seeWeekAfter() {
      filterActions.onTimeSelected(ExploreTimeFilter.nextWeek);
      // Another list, so it is read from its start.
      Scrollable.maybeOf(context)?.position.jumpTo(0);
    }

    // The list ends after seven days, and the city does not.
    final last =
        more ??
        (state.searching ||
                expanded ||
                state.filters.timeFilter != defaultExploreTimeFilter
            ? null
            : CatchSectionMore(
                key: const ValueKey<String>('explore-week-after'),
                label: l10n.exploreSeeWeekAfter,
                onPressed: seeWeekAfter,
              ));
    return CatchDataBody<ExploreState?>(
      data: switch (state.status) {
        ExploreStatus.loading => const CatchData.loading(),
        ExploreStatus.content => CatchData.ready(state),
        // What is loaded so far has nothing that fits, and there is more.
        ExploreStatus.empty when more != null => CatchData.ready(state),
        ExploreStatus.error => catchDataFailed(
          context,
          state.error!,
          failed: l10n.exploreEventsFailedTitle,
          errorContext: AppErrorContext.explore,
          onRetry: body.onRetry,
        ),
        ExploreStatus.launching => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.city,
            title: l10n.exploreLaunchingTitle(city: state.city.label),
            message: l10n.exploreLaunchingMessage(city: state.city.label),
            actions: [
              if (body.onChangeCity != null)
                CatchButton(
                  label: l10n.exploreChangeCity,
                  variant: CatchButtonVariant.secondary,
                  onPressed: body.onChangeCity,
                ),
            ],
          ),
        ),
        ExploreStatus.empty => CatchData.empty(
          CatchEmptyState(
            icon: state.searching ? CatchIcons.noResults : CatchIcons.explore,
            title: state.searching
                ? l10n.exploreSearchEmptyTitle(query: state.query.trim())
                : filtered
                ? l10n.exploreExploreMapScreenTitleNoEventsMatchMap
                : l10n.exploreEmptyTitle(city: state.city.label),
            message: windowEmpty,
            actions: [
              if (state.searching && state.sheetFilterCount > 0)
                CatchButton(
                  key: const ValueKey<String>('explore-clear-search-filters'),
                  label: l10n.exploreExploreScreenLabelClearSearchAndFilters,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () {
                    body.onQueryChanged('');
                    filterActions.onClearFilters();
                  },
                )
              else if (state.searching)
                CatchButton(
                  label: l10n.exploreClearSearch,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () => body.onQueryChanged(''),
                )
              // One way out: clearing the filters also shows every format.
              else if (state.sheetFilterCount > 0)
                CatchButton(
                  key: const ValueKey<String>('explore-clear-filters'),
                  label: l10n.exploreExploreScreenLabelClearFilters,
                  variant: CatchButtonVariant.secondary,
                  onPressed: filterActions.onClearFilters,
                )
              else if (state.format != null)
                CatchButton(
                  label: l10n.exploreShowEveryFormat,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () => body.onFormatSelected(null),
                )
              else ...[
                CatchButton(
                  label: l10n.exploreSeeWeekAfter,
                  variant: CatchButtonVariant.secondary,
                  onPressed: seeWeekAfter,
                ),
                if (body.onChangeCity != null)
                  CatchButton(
                    label: l10n.exploreChangeCity,
                    variant: CatchButtonVariant.quiet,
                    onPressed: body.onChangeCity,
                  ),
              ],
            ],
          ),
        ),
      },
      // The search and the filters stay over whatever the list has to say.
      header: CatchStack(
        children: [
          if (!expanded)
            CatchSearchField(
              key: const ValueKey<String>('explore-search'),
              value: state.query,
              placeholder: l10n.exploreSearchPlaceholder,
              semanticLabel: l10n.exploreSearchPlaceholder,
              onChanged: body.onQueryChanged,
              filterCount: body.filterCount,
              // A city that has not launched has nothing to filter.
              onFilter: state.status == ExploreStatus.launching
                  ? null
                  : body.onFilter,
            ),
          if (state.status != ExploreStatus.launching)
            expanded
                // The desktop board's one filter row: the format chips and, at
                // the far end, the time chips, wrapping when the window is
                // narrow.
                ? CatchStack(
                    direction: CatchStackDirection.row,
                    justify: CatchStackJustify.between,
                    align: CatchStackAlign.center,
                    wrap: true,
                    children: [
                      formats,
                      if (!state.searching)
                        CatchRail(
                          label: l10n.exploreTimesLabel,
                          wrap: CatchRailMode.always,
                          children: [
                            for (final filter in ExploreTimeFilter.values)
                              CatchChip.selectable(
                                key: ValueKey<String>(
                                  'explore-time-${filter.name}',
                                ),
                                label: exploreTimeLabel(l10n, filter),
                                selected: state.filters.timeFilter == filter,
                                onChanged: (_) =>
                                    filterActions.onTimeSelected(filter),
                              ),
                          ],
                        ),
                    ],
                  )
                : formats,
          if (state.status != ExploreStatus.launching &&
              activeExploreFilterCount(applied) > 0)
            ExploreAppliedFilterRail(filters: applied, actions: filterActions),
          if (body.failures.refresh case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.explore),
          if (body.failures.location case final failure?)
            ExploreLocationNotice(
              failure: failure,
              onOpenSettings: body.onOpenLocationSettings,
            ),
        ],
      ),
      // No stand-in for an event and its organizer: the builder draws the
      // usual shape itself.
      sample: null,
      sectionsBuilder: (shown) => [
        if (shown == null)
          for (final _ in const ['first', 'second'])
            CatchSection(
              title: CatchSkeleton.sampleDateText,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchRail(
                  label: CatchSkeleton.sampleDateText,
                  wrap: compact ? CatchRailMode.never : CatchRailMode.always,
                  itemWidth: CatchLayout.recommendationRailItemMinWidth,
                  children: [
                    for (final format in const [
                      CatchFormat.games,
                      CatchFormat.run,
                      CatchFormat.dinner,
                    ])
                      CatchEventCard(
                        variant: CatchEventCardVariant.compact,
                        title: CatchSkeleton.sampleRecordTitle,
                        format: format,
                        when: CatchSkeleton.sampleTimestampText,
                        place: CatchSkeleton.sampleLocationText,
                        price: CatchSkeleton.sampleTimestampText,
                      ),
                  ],
                ),
              ],
            )
        else ...[
          if (expanded) ...[
            ...editorial,
            if (listed.isNotEmpty || picked.isEmpty || more != null)
              CatchSection(
                title: windowTitle,
                dividers: CatchSectionPlacement.spaced,
                empty: windowEmpty,
                more: more,
                children: [
                  if (listed.isNotEmpty)
                    CatchRail(
                      label: windowTitle,
                      wrap: CatchRailMode.always,
                      itemWidth: CatchLayout.recommendationRailItemMinWidth,
                      children: [
                        for (final entry in listed)
                          ExploreEventCard(
                            key: ValueKey<String>('explore-event-${entry.id}'),
                            entry: entry,
                            now: body.now,
                            variant: CatchEventCardVariant.compact,
                            onTap: () => body.onOpenEntry(entry),
                          ),
                      ],
                    ),
                ],
              ),
          ] else
            for (final (index, section) in state.sections.indexed) ...[
              CatchSection(
                key: ValueKey<String>('explore-section-${section.kind.name}'),
                title: _sectionTitle(l10n, section.kind, windowTitle),
                dividers: CatchSectionPlacement.spaced,
                empty: section.kind == ExploreSectionKind.tonight
                    ? (state.format == null
                          ? l10n.exploreTonightEmpty
                          : l10n.exploreTonightEmptyFormat)
                    : windowEmpty,
                more: section == state.sections.last ? last : null,
                children: [
                  // Tonight leads with full-width covers.
                  if (section.kind == ExploreSectionKind.tonight)
                    for (final entry in section.entries)
                      ExploreEventCard(
                        key: ValueKey<String>('explore-event-${entry.id}'),
                        entry: entry,
                        now: body.now,
                        variant: CatchEventCardVariant.cover,
                        onTap: () => body.onOpenEntry(entry),
                      )
                  // Later days are compact cards that scroll sideways on a
                  // phone and wrap into rows on a wider window, in time order.
                  else if (section.entries.isNotEmpty)
                    CatchRail(
                      label: _sectionTitle(l10n, section.kind, windowTitle),
                      wrap: compact
                          ? CatchRailMode.never
                          : CatchRailMode.always,
                      itemWidth: CatchLayout.recommendationRailItemMinWidth,
                      children: [
                        for (final entry in section.entries)
                          ExploreEventCard(
                            key: ValueKey<String>('explore-event-${entry.id}'),
                            entry: entry,
                            now: body.now,
                            variant: CatchEventCardVariant.compact,
                            onTap: () => body.onOpenEntry(entry),
                          ),
                      ],
                    ),
                ],
              ),
              if (index == 0) ...editorial,
            ],
          // A search or a filter can leave no event of those loaded so far,
          // with more to look through.
          if (!expanded && state.sections.isEmpty && more != null)
            CatchSection(
              title: windowTitle,
              empty: windowEmpty,
              more: more,
              children: const [],
            ),
          // The city's organisers: a short list with a link under it
          // that shows the rest in place.
          if (organizers.isNotEmpty)
            CatchSection(
              key: const ValueKey<String>('explore-organizers'),
              title: state.searching
                  ? l10n.exploreExploreFilterRailTextOrganizers
                  : l10n.exploreOrganizersTitle(city: state.city.label),
              columns: 2,
              more: organizers.length <= exploreOrganizerPreviewCount
                  ? null
                  : CatchSectionMore(
                      label: _allOrganizers
                          ? l10n.exploreOrganizersShowFewer
                          : l10n.exploreOrganizersShowAll(
                              count: organizers.length,
                            ),
                      onPressed: () =>
                          setState(() => _allOrganizers = !_allOrganizers),
                    ),
              children: [
                for (final entry in shownOrganizers)
                  // One child with its row, so both stay in one column.
                  CatchStack(
                    children: [
                      if (body.failures.follow case (
                        :final organizerId,
                        :final error,
                      ) when organizerId == entry.organizer.id)
                        CatchLocalizedErrorBanner(
                          error,
                          context: AppErrorContext.organizer,
                        ),
                      CatchPersonRow(
                        key: ValueKey<String>(
                          'explore-organizer-${entry.organizer.id}',
                        ),
                        name: entry.organizer.name,
                        support: _organizerLine(entry.organizer),
                        imageUrl: entry.organizer.logoPhotoUrl,
                        onTap: () => body.onOpenOrganizer(entry),
                        action: switch (entry.follow) {
                          ExploreOrganizerMembershipActionState.hidden => null,
                          ExploreOrganizerMembershipActionState.signInGate ||
                          ExploreOrganizerMembershipActionState.follow =>
                            CatchRowEndAction(
                              label: l10n.exploreFollow,
                              onPressed: () => body.onFollow(entry),
                            ),
                          ExploreOrganizerMembershipActionState.following =>
                            CatchRowEndAction(
                              label: l10n.exploreFollowing,
                              onPressed: () => body.onFollow(entry),
                            ),
                        },
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

String _sectionTitle(
  AppLocalizations l10n,
  ExploreSectionKind kind,
  String windowTitle,
) => switch (kind) {
  ExploreSectionKind.tonight => l10n.exploreSectionTonight,
  ExploreSectionKind.thisWeekend => l10n.exploreSectionThisWeekend,
  ExploreSectionKind.comingUp => l10n.exploreSectionComingUp,
  ExploreSectionKind.window => windowTitle,
};

String exploreFormatLabel(AppLocalizations l10n, CatchFormat? format) =>
    switch (format) {
      null => l10n.exploreFormatEverything,
      CatchFormat.games => l10n.exploreFormatGames,
      CatchFormat.run => l10n.exploreFormatRun,
      CatchFormat.dinner => l10n.exploreFormatDinner,
      CatchFormat.courts => l10n.exploreFormatCourts,
      CatchFormat.nightsOut => l10n.exploreFormatNightsOut,
    };

/// Everything, then each format in the board's order.
const List<CatchFormat?> exploreFormatOptions = <CatchFormat?>[
  null,
  CatchFormat.games,
  CatchFormat.run,
  CatchFormat.dinner,
  CatchFormat.courts,
  CatchFormat.nightsOut,
];

/// One feed entry as an event card. Catch events lead with their photo, or
/// the title on the format colour, then the organiser and place and the
/// price with the places left; an event hosted elsewhere is a tile that
/// names its source and links out.
class ExploreEventCard extends StatelessWidget {
  const ExploreEventCard({
    super.key,
    required this.entry,
    required this.now,
    required this.onTap,
    this.variant,
  });

  final ExploreEntry entry;
  final DateTime now;
  final VoidCallback onTap;

  /// Cover or compact for a Catch event; null picks cover when the event has
  /// a photo and compact when it has none. Hosted-elsewhere events are
  /// always the external tile.
  final CatchEventCardVariant? variant;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = entry.item;
    if (item != null) {
      final event = item.event;
      final photo = event.photoUrl;
      final hasPhoto = photo != null && photo.isNotEmpty;
      final spots = event.capacityLimit > 0 ? event.spotsRemaining : null;
      final price = eventPriceLabel(
        l10n,
        event,
        quotedPriceInPaise: item.availability?.quotedPriceInPaise,
      );
      return CatchEventCard(
        variant:
            variant ??
            (hasPhoto
                ? CatchEventCardVariant.cover
                : CatchEventCardVariant.compact),
        title: event.title,
        format: catchFormatForActivity(event.activityKind),
        formatLabel: event.eventFormat.label,
        when: exploreWhenLabel(l10n, event.localStartTime, now),
        place: _joined([
          item.organizer.name,
          event.locationName,
          DistanceFormatter.away(l10n, item.distanceFromUserKm),
        ]),
        price: spots != null && spots > 0
            ? l10n.explorePriceWithPlaces(price: price, count: spots)
            : price,
        flag: item.status == EventTileStatus.full ? l10n.exploreFlagFull : null,
        imageUrl: hasPhoto ? photo : null,
        status: switch (item.status) {
          EventTileStatus.cancelled => CatchEventCardStatus.cancelled,
          EventTileStatus.past => CatchEventCardStatus.past,
          _ => null,
        },
        onTap: onTap,
      );
    }
    final external = entry.external!;
    final event = external.event;
    return CatchEventCard(
      variant: CatchEventCardVariant.external,
      title: event.title,
      format: catchFormatForActivity(event.activityKind),
      formatLabel: event.activityKind.label,
      source: l10n.exploreExternalSource(platform: event.platformLabel),
      when: exploreWhenLabel(l10n, event.localStartTime, event.localTime(now)),
      place: _joined([
        event.meetingPoint,
        DistanceFormatter.away(l10n, external.distanceFromUserKm),
      ]),
      price: externalEventPriceLabel(l10n, event),
      linkLabel: l10n.exploreExternalLink,
      onTap: event.primaryExternalUri == null ? null : onTap,
      semanticLabel: l10n.exploreExternalSemantics(
        title: event.title,
        platform: event.platformLabel,
      ),
    );
  }
}

/// A "For you" pick's price line, with the places left when there are some.
String _forYouPrice(AppLocalizations l10n, Event event) {
  final price = eventPriceLabel(l10n, event);
  final spots = event.capacityLimit > 0 ? event.spotsRemaining : null;
  return spots != null && spots > 0
      ? l10n.explorePriceWithPlaces(price: price, count: spots)
      : price;
}

/// A pick's photo, or null so the card shows the format colour.
String? _forYouPhoto(Event event) {
  final photo = event.photoUrl;
  return photo == null || photo.trim().isEmpty ? null : photo;
}

/// Why a pick is on the rail, for its badge. Full events never reach the
/// rail, so the badge is free for the reason.
String _reasonLabel(
  AppLocalizations l10n,
  ExploreRecommendationReason reason,
) => switch (reason) {
  ExploreRecommendationReason.followed => l10n.exploreForYouReasonFollowed,
  ExploreRecommendationReason.distance => l10n.exploreForYouReasonDistance,
  ExploreRecommendationReason.pace => l10n.exploreForYouReasonPace,
  ExploreRecommendationReason.morning => l10n.exploreForYouReasonMorning,
  ExploreRecommendationReason.afternoon => l10n.exploreForYouReasonAfternoon,
  ExploreRecommendationReason.evening => l10n.exploreForYouReasonEvening,
  ExploreRecommendationReason.nearby => l10n.exploreForYouReasonNearby,
};

/// "Tonight · 7:30 PM" for this evening, "Today · 3 PM" earlier today,
/// otherwise "Sat 13 · 6:30 AM".
String exploreWhenLabel(AppLocalizations l10n, DateTime start, DateTime now) {
  final time = EventFormatters.time(start);
  final sameDay =
      start.year == now.year &&
      start.month == now.month &&
      start.day == now.day;
  if (sameDay) {
    return start.hour >= 18
        ? l10n.exploreWhenTonight(time: time)
        : l10n.exploreWhenToday(time: time);
  }
  return l10n.exploreWhenDay(
    day: '${EventFormatters.shortWeekday(start)} ${start.day}',
    time: time,
  );
}

String _joined(Iterable<String?> parts) => parts
    .whereType<String>()
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .join(' · ');

/// Up to two of the organiser's own tags and its area, leaving out tags that
/// only name the place.
String _organizerLine(Organizer organizer) {
  final area = organizer.area.trim();
  final places = {
    organizer.location.trim().toLowerCase(),
    cityLabel(organizer.location.trim()).toLowerCase(),
    area.toLowerCase(),
  };
  return _joined([
    ...organizer.tags
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty && !places.contains(tag.toLowerCase()))
        .take(2),
    area,
  ]).sentenceStart;
}
