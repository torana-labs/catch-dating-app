// architecture: provider-free
import 'package:catch_consumer_app/cross_paths/cross_paths_explore_card.dart';
import 'package:catch_consumer_app/explore/explore_organizer_display_state.dart';
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/explore/widgets/explore_filter_rail.dart';
import 'package:catch_discovery/domain/explore_event_recommendation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_price_copy.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/l10n/distance_formatter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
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
    required this.onTimeSelected,
    required this.onOpenEntry,
    required this.onOpenOrganizer,
    required this.onFollow,
    required this.onLoadMore,
    required this.onChangeCity,
    required this.filterActions,
    required this.onRetry,
    this.nearby = const [],
    this.onOpenPersonEvent,
    this.onOpenPerson,
    this.onPersonSeen,
    this.onOpenRecommendation,
  });

  final ExploreState state;

  /// The clock "Tonight" and day names read from.
  final DateTime now;
  final ValueChanged<String> onQueryChanged;

  /// How many filters are on, for the Filter button in the search field.
  final int filterCount;

  /// Opens the filter sheet, from the search field.
  final VoidCallback onFilter;
  final ValueChanged<CatchFormat?> onFormatSelected;
  final ValueChanged<ExploreTimeFilter> onTimeSelected;
  final ValueChanged<ExploreEntry> onOpenEntry;
  final ValueChanged<ExploreOrganizerEntry> onOpenOrganizer;
  final ValueChanged<ExploreOrganizerEntry> onFollow;
  final VoidCallback onLoadMore;

  /// Opens the city picker; null while the city list is unavailable.
  final VoidCallback? onChangeCity;

  /// What the applied-filter chips and the empty state's clear action do.
  final ExploreFilterActions filterActions;

  /// Reads the part that failed again.
  final ValueChanged<ExploreRetryTarget> onRetry;

  /// Real events in the city, under the message when a search or the filters
  /// leave nothing.
  final List<Widget> nearby;

  /// Cross Paths: the person's event, their profile preview, and the first
  /// time their card shows.
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPersonEvent;
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPerson;
  final ValueChanged<ExploreCrossPathsEntry>? onPersonSeen;

  /// Opens an event from the "For you" rail.
  final ValueChanged<ExploreEventRecommendation>? onOpenRecommendation;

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
    final windowTitle = l10n.exploreWindowTitle(
      when: _timeLabel(l10n, state.filters.timeFilter),
      city: state.city.label,
      count: state.entries.length,
    );
    final formatChips = [
      for (final option in exploreFormatOptions)
        CatchChip.choice(
          key: ValueKey<String>('explore-format-${option?.name ?? 'all'}'),
          label: exploreFormatLabel(l10n, option),
          selected: state.format == option,
          mode: CatchChipMode.single,
          dot: option,
          colourWhenSelected: true,
          onPressed: () => body.onFormatSelected(option),
        ),
    ];
    // Cross Paths people beside the events they are going to: two across on
    // a wide window, stacked otherwise.
    final crossPaths = CatchFilled.of(state.people);
    final people = crossPaths == null
        ? null
        : CatchSection(
            key: const ValueKey<String>('explore-people'),
            dividers: CatchSectionPlacement.spaced,
            columns: expanded ? 2 : null,
            children: [
              for (final person in crossPaths)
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
    final forYou = state.forYou;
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
      ?people,
    ];
    final organizers = state.organizers;
    final shownOrganizers = CatchFilled.of(
      _allOrganizers
          ? organizers
          : organizers.take(exploreOrganizerPreviewCount).toList(),
    );
    final empty = state.status == ExploreStatus.empty ? _emptyPage(l10n) : null;
    // The message leads when there are events to put under it, and sits in
    // the middle of the page when it is alone.
    final emptyLeads = empty != null && body.nearby.isNotEmpty;
    final failedTarget = state.retryTarget;
    final onChangeCity = body.onChangeCity;
    return CatchPageBody.screen(
      body: switch (state.status) {
        ExploreStatus.launching => CatchEmptyState.because(
          onChangeCity == null
              // The city list is not in, so there is no other city to offer.
              ? CatchEmptyReason.fillsItself(
                  title: l10n.emptyExploreCityNotOpenYetTitle(
                    city: state.city.label,
                  ),
                )
              : CatchEmptyReason.needsFirst(
                  title: l10n.emptyExploreCityNotOpenYetTitle(
                    city: state.city.label,
                  ),
                  message: l10n.emptyExploreCityNotOpenYetBody,
                  action: CatchEmptyAction(
                    label: l10n.exploreChangeCity,
                    onPressed: onChangeCity,
                  ),
                ),
          icon: CatchIcons.city,
        ),
        ExploreStatus.empty when !emptyLeads => CatchEmptyState.because(
          empty!,
          icon: state.searching ? CatchIcons.search : CatchIcons.explore,
        ),
        ExploreStatus.error when failedTarget != null =>
          CatchLocalizedErrorState(
            state.error!,
            title: failedTarget == ExploreRetryTarget.search
                ? l10n.loadFailedTheSearch
                : l10n.loadFailedEvents,
            context: AppErrorContext.explore,
            onRetry: () => body.onRetry(failedTarget),
          ),
        _ => null,
      },
      children: [
        if (!expanded)
          CatchSearchField(
            key: const ValueKey<String>('explore-search'),
            copy: catchSearchFieldCopy(l10n),
            contract:
                CatchContractConstraints.exploreSearchCallablePayloadQuery,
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
                  gap: CatchStackGap.g16,
                  wrap: true,
                  children: [
                    CatchStack(
                      direction: CatchStackDirection.row,
                      gap: CatchStackGap.g8,
                      wrap: true,
                      children: formatChips,
                    ),
                    CatchStack(
                      direction: CatchStackDirection.row,
                      gap: CatchStackGap.g8,
                      children: [
                        for (final filter in ExploreTimeFilter.values)
                          // Every date is offered where a stretch has nothing
                          // on, and shows here once it is picked.
                          if (filter != ExploreTimeFilter.everyDate ||
                              state.filters.timeFilter == filter)
                            CatchChip.choice(
                              key: ValueKey<String>(
                                'explore-time-${filter.name}',
                              ),
                              label: _timeLabel(l10n, filter),
                              selected: state.filters.timeFilter == filter,
                              mode: CatchChipMode.single,
                              onPressed: () => body.onTimeSelected(filter),
                            ),
                      ],
                    ),
                  ],
                )
              : CatchRail(
                  label: l10n.exploreFormatsLabel,
                  wrap: CatchRailMode.never,
                  children: formatChips,
                ),
        if (state.status != ExploreStatus.launching &&
            state.sheetFilterCount > 0)
          ExploreAppliedFilterRail(
            filters: state.filters,
            showJoinedOnly: filterActions.showJoinedOnly,
            onDistanceFilterSelected: filterActions.onDistanceFilterSelected,
            onToggleJoinedOnly: filterActions.onToggleJoinedOnly,
            onToggleHighRatedOnly: filterActions.onToggleHighRatedOnly,
            onToggleActivityTag: filterActions.onToggleActivityTag,
            onToggleArea: filterActions.onToggleArea,
          ),
        if (state.status == ExploreStatus.loading)
          CatchSkeleton.content(
            child: CatchSection(
              title: CatchSkeleton.sampleDateText,
              dividers: CatchSectionPlacement.spaced,
              columns: 2,
              children: [
                for (final format in [CatchFormat.games, CatchFormat.run])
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
          ),
        if (emptyLeads)
          CatchEmptyState.because(
            empty,
            icon: CatchIcons.search,
            next: body.nearby,
          ),
        if (state.status == ExploreStatus.content) ...[
          if (expanded) ...editorial,
          if (expanded)
            CatchSection(
              title: windowTitle,
              dividers: CatchSectionPlacement.none,
              whenEmpty: _emptySection(l10n),
              children: [
                if (state.entries.isNotEmpty)
                  CatchRail(
                    label: windowTitle,
                    wrap: CatchRailMode.always,
                    itemWidth: CatchLayout.recommendationRailItemMinWidth,
                    children: [
                      for (final entry in state.entries)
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
            )
          else
            for (final (index, section) in state.sections.indexed) ...[
              // A search or the filters answer for the whole week, so an
              // empty evening among other results is not worth a row.
              if (section.entries.isNotEmpty ||
                  (!state.searching && state.sheetFilterCount == 0) ||
                  (!state.searching && state.entries.isEmpty))
                CatchSection(
                  key: ValueKey<String>('explore-section-${section.kind.name}'),
                  title: _sectionTitle(l10n, section.kind, windowTitle),
                  dividers: CatchSectionPlacement.spaced,
                  whenEmpty: _emptySection(l10n, section.kind),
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
                              key: ValueKey<String>(
                                'explore-event-${entry.id}',
                              ),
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
          if (state.hasMore)
            CatchButton(
              key: const ValueKey<String>('explore-load-more'),
              label: l10n.exploreLoadMore,
              variant: CatchButtonVariant.secondary,
              status: state.isLoadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              fullWidth: !expanded,
              onPressed: state.isLoadingMore ? null : body.onLoadMore,
            ),
          if (state.searchFailed)
            CatchSection.failed(
              key: const ValueKey<String>('explore-search-failed'),
              message: l10n.loadFailedTheSearch,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: () => body.onRetry(ExploreRetryTarget.search),
            ),
          if (state.organizersLoading)
            CatchSection.loading(
              key: const ValueKey<String>('explore-organizers-loading'),
              title: l10n.exploreOrganizersTitle,
            ),
          if (state.organizersFailed)
            CatchSection.failed(
              key: const ValueKey<String>('explore-organizers-failed'),
              title: l10n.exploreOrganizersTitle,
              message: l10n.loadFailedOrganizers,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: () => body.onRetry(ExploreRetryTarget.organizers),
            ),
          // Organisers near the viewer: a short list with a link under it
          // that shows the rest in place.
          if (shownOrganizers != null)
            CatchStack(
              gap: CatchStackGap.g8,
              align: CatchStackAlign.start,
              children: [
                CatchSection(
                  key: const ValueKey<String>('explore-organizers'),
                  title: l10n.exploreOrganizersTitle,
                  columns: 2,
                  children: [
                    for (final entry in shownOrganizers)
                      CatchIndexRow(
                        key: ValueKey<String>(
                          'explore-organizer-${entry.organizer.id}',
                        ),
                        title: entry.organizer.name,
                        subtitle: _joined([
                          ..._organizerTags(entry.organizer),
                          entry.organizer.area,
                        ]),
                        leading: CatchAvatar.system(
                          size: CatchAvatarSize.md,
                          name: entry.organizer.name,
                          imageUrl: entry.organizer.logoPhotoUrl,
                        ),
                        onTap: () => body.onOpenOrganizer(entry),
                        end: switch (entry.follow) {
                          ExploreOrganizerMembershipActionState.hidden =>
                            const CatchRowEnd.opens(),
                          ExploreOrganizerMembershipActionState.signInGate ||
                          ExploreOrganizerMembershipActionState.follow =>
                            CatchRowEnd.action(
                              label: l10n.exploreFollow,
                              onPressed: () => body.onFollow(entry),
                            ),
                          ExploreOrganizerMembershipActionState.following =>
                            CatchRowEnd.action(
                              label: l10n.exploreFollowing,
                              onPressed: () => body.onFollow(entry),
                            ),
                        },
                      ),
                  ],
                ),
                // The see-all link sits under the rows it extends.
                if (organizers.length > exploreOrganizerPreviewCount)
                  CatchButton.text(
                    label: _allOrganizers
                        ? l10n.exploreOrganizersShowFewer
                        : l10n.exploreOrganizersShowAll(
                            count: organizers.length,
                          ),
                    onPressed: () =>
                        setState(() => _allOrganizers = !_allOrganizers),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  /// Why the whole page has nothing, and the way out of it.
  CatchEmptyReason _emptyPage(AppLocalizations l10n) {
    final state = widget.state;
    final clearFilters = widget.filterActions.onClearFilters;
    final filtered = state.sheetFilterCount > 0;
    if (state.searching) {
      return CatchEmptyReason.noMatch(
        title: l10n.emptyExploreSearchWithNoMatchTitle(
          search: state.query.trim(),
        ),
        message: l10n.emptyExploreSearchWithNoMatchBody,
        clear: filtered
            ? CatchEmptyAction(
                key: const ValueKey<String>('explore-clear-search-filters'),
                label: l10n.exploreExploreScreenLabelClearSearchAndFilters,
                onPressed: () {
                  widget.onQueryChanged('');
                  clearFilters();
                },
              )
            : CatchEmptyAction(
                key: const ValueKey<String>('explore-clear-search'),
                label: l10n.exploreClearSearch,
                onPressed: () => widget.onQueryChanged(''),
              ),
      );
    }
    if (filtered || state.format != null) {
      return CatchEmptyReason.noMatch(
        title: l10n.emptyExploreFiltersWithNoMatchTitle,
        clear: filtered
            ? CatchEmptyAction(
                key: const ValueKey<String>('explore-clear-filters'),
                label: l10n.exploreExploreScreenLabelClearFilters,
                onPressed: clearFilters,
              )
            : CatchEmptyAction(
                key: const ValueKey<String>('explore-every-format'),
                label: l10n.exploreShowEveryFormat,
                onPressed: () => widget.onFormatSelected(null),
              ),
      );
    }
    final title = l10n.emptyExploreNothingInTheCityTitle(
      city: state.city.label,
    );
    final message = l10n.emptyExploreNothingInTheCityBody;
    if (state.filters.timeFilter == ExploreTimeFilter.everyDate) {
      return CatchEmptyReason.fillsItself(title: title, message: message);
    }
    return CatchEmptyReason.noMatch(
      title: title,
      message: message,
      clear: CatchEmptyAction(
        key: const ValueKey<String>('explore-every-date'),
        label: l10n.exploreSeeEveryDate,
        onPressed: () => widget.onTimeSelected(ExploreTimeFilter.everyDate),
      ),
    );
  }

  /// Why one group of the feed has nothing, while the page still has more to
  /// show. [kind] is null for the one window an expanded screen lists.
  CatchEmptyReason _emptySection(
    AppLocalizations l10n, [
    ExploreSectionKind? kind,
  ]) {
    final state = widget.state;
    if (state.searching) {
      return CatchEmptyReason.noMatch(
        title: l10n.emptyExploreSearchWithNoMatchTitle(
          search: state.query.trim(),
        ),
        clear: CatchEmptyAction(
          label: l10n.exploreExploreScreenLabelClear,
          onPressed: () => widget.onQueryChanged(''),
        ),
      );
    }
    if (state.sheetFilterCount > 0) {
      return CatchEmptyReason.noMatch(
        title: l10n.emptyExploreFiltersWithNoMatchTitle,
        clear: CatchEmptyAction(
          label: l10n.exploreExploreScreenLabelClear,
          onPressed: widget.filterActions.onClearFilters,
        ),
      );
    }
    final time = state.filters.timeFilter;
    final tonight =
        kind == ExploreSectionKind.tonight || time == ExploreTimeFilter.tonight;
    if (state.format != null) {
      return CatchEmptyReason.noMatch(
        title: tonight
            ? l10n.emptyExploreTonightOneFormatPickedTitle
            : l10n.emptyExploreFiltersWithNoMatchTitle,
        clear: CatchEmptyAction(
          key: const ValueKey<String>('explore-section-every-format'),
          label: l10n.emptyExploreTonightOneFormatPickedAction,
          onPressed: () => widget.onFormatSelected(null),
        ),
      );
    }
    if (tonight) {
      return CatchEmptyReason.fillsItself(title: l10n.emptyExploreTonightTitle);
    }
    if (time == ExploreTimeFilter.everyDate) {
      return CatchEmptyReason.fillsItself(
        title: l10n.emptyExploreNothingInTheCityTitle(city: state.city.label),
      );
    }
    return CatchEmptyReason.noMatch(
      title: time == ExploreTimeFilter.nextWeek
          ? l10n.emptyExploreNextWeekTitle
          : l10n.emptyExploreOnATabletTheWeeksRowTitle,
      clear: CatchEmptyAction(
        key: const ValueKey<String>('explore-section-every-date'),
        label: l10n.emptyExploreOnATabletTheWeeksRowAction,
        onPressed: () => widget.onTimeSelected(ExploreTimeFilter.everyDate),
      ),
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

/// The Filters sheet's choices as the applied-filter chips and the empty
/// state's clear action use them.
@immutable
class ExploreFilterActions {
  const ExploreFilterActions({
    required this.showJoinedOnly,
    required this.onDistanceFilterSelected,
    required this.onToggleJoinedOnly,
    required this.onToggleHighRatedOnly,
    required this.onToggleActivityTag,
    required this.onToggleArea,
    required this.onClearFilters,
  });

  /// Following-only needs an account.
  final bool showJoinedOnly;
  final ValueChanged<ExploreDistanceFilter> onDistanceFilterSelected;
  final VoidCallback onToggleJoinedOnly;
  final VoidCallback onToggleHighRatedOnly;
  final ValueChanged<String> onToggleActivityTag;
  final ValueChanged<String> onToggleArea;
  final VoidCallback onClearFilters;
}

String _timeLabel(AppLocalizations l10n, ExploreTimeFilter filter) =>
    switch (filter) {
      ExploreTimeFilter.tonight => l10n.exploreExploreFilterRailLabelTonight,
      ExploreTimeFilter.thisWeek => l10n.exploreExploreFilterRailLabelThisWeek,
      ExploreTimeFilter.nextWeek => l10n.exploreTimeNextWeek,
      ExploreTimeFilter.everyDate =>
        l10n.emptyExploreOnATabletTheWeeksRowAction,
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
      when: exploreWhenLabel(l10n, event.startTime, now),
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

/// Up to two of the organiser's own tags, leaving out place names the row
/// already shows.
List<String> _organizerTags(Organizer organizer) {
  final places = {
    organizer.location.trim().toLowerCase(),
    cityLabel(organizer.location.trim()).toLowerCase(),
    organizer.area.trim().toLowerCase(),
  };
  return organizer.tags
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty && !places.contains(tag.toLowerCase()))
      .take(2)
      .toList(growable: false);
}
