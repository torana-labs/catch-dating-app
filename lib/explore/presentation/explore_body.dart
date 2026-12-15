// architecture: provider-free
import 'package:catch_dating_app/contexts/events/domain/event_extensions.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/cross_paths/cross_paths.dart';
import 'package:catch_dating_app/events/shared/event_tiles/event_tiles.dart';
import 'package:catch_dating_app/explore/presentation/explore_organizer_display_state.dart';
import 'package:catch_dating_app/explore/presentation/explore_state.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_dating_app/explore/presentation/widgets/explore_filter_rail.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/l10n/distance_formatter.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How many organisers show before "Show all".
const int exploreOrganizerPreviewCount = 3;

/// Explore in board order: the search field (in the top bar on expanded
/// windows), the format chips, then the week. Compact and medium windows
/// group it into Tonight, This weekend and Coming up; expanded windows add
/// the time chips and lay the whole window out as one grid. Organisers near
/// the viewer close the feed.
class ExploreBody extends StatelessWidget {
  const ExploreBody({
    super.key,
    required this.state,
    required this.now,
    required this.onQueryChanged,
    required this.onFormatSelected,
    required this.onTimeSelected,
    required this.onOpenEntry,
    required this.onOpenOrganizer,
    required this.onFollow,
    required this.onLoadMore,
    required this.onChangeCity,
    required this.filterActions,
    this.onOpenPersonEvent,
    this.onOpenPerson,
    this.onPersonSeen,
  });

  final ExploreState state;

  /// The clock "Tonight" and day names read from.
  final DateTime now;
  final ValueChanged<String> onQueryChanged;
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

  /// Cross Paths: the person's event, their profile preview, and the first
  /// time their card shows.
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPersonEvent;
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPerson;
  final ValueChanged<ExploreCrossPathsEntry>? onPersonSeen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final expanded =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
    final windowTitle = l10n.exploreWindowTitle(
      when: _timeLabel(l10n, state.filters.timeFilter),
      city: state.city.label,
      count: state.entries.length,
    );
    final windowEmpty = state.searching
        ? l10n.exploreSearchEmptyMessage
        : l10n.exploreEmptyMessage;
    return CatchPageBody.screen(
      children: [
        if (!expanded)
          CatchSearchField.expanded(
            key: const ValueKey<String>('explore-search'),
            copy: catchSearchFieldCopy(l10n),
            contract:
                CatchContractConstraints.exploreSearchCallablePayloadQuery,
            value: state.query,
            placeholder: l10n.exploreSearchPlaceholder,
            semanticLabel: l10n.exploreSearchPlaceholder,
            onChanged: onQueryChanged,
          ),
        if (state.status != ExploreStatus.launching)
          expanded
              ? _ExpandedChips(
                  format: state.format,
                  timeFilter: state.filters.timeFilter,
                  onFormatSelected: onFormatSelected,
                  onTimeSelected: onTimeSelected,
                )
              : _FormatRail(
                  format: state.format,
                  onFormatSelected: onFormatSelected,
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
        // The screen draws errors in place of the body.
        if (state.status == ExploreStatus.loading) const _ExploreLoading(),
        if (state.status == ExploreStatus.launching)
          CatchEmptyState(
            icon: CatchIcons.city,
            title: l10n.exploreLaunchingTitle(city: state.city.label),
            message: l10n.exploreLaunchingMessage(city: state.city.label),
            actions: [
              if (onChangeCity != null)
                CatchButton(
                  label: l10n.exploreChangeCity,
                  variant: CatchButtonVariant.secondary,
                  onPressed: onChangeCity,
                ),
            ],
          ),
        if (state.status == ExploreStatus.empty)
          CatchEmptyState(
            icon: state.searching ? CatchIcons.noResults : CatchIcons.explore,
            title: state.searching
                ? l10n.exploreSearchEmptyTitle(query: state.query.trim())
                : l10n.exploreEmptyTitle(city: state.city.label),
            message: windowEmpty,
            actions: [
              if (state.searching && state.sheetFilterCount > 0)
                CatchButton(
                  key: const ValueKey<String>('explore-clear-search-filters'),
                  label: l10n.exploreExploreScreenLabelClearSearchAndFilters,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () {
                    onQueryChanged('');
                    filterActions.onClearFilters();
                  },
                )
              else if (state.searching)
                CatchButton(
                  label: l10n.exploreClearSearch,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () => onQueryChanged(''),
                )
              else if (state.format != null)
                CatchButton(
                  label: l10n.exploreShowEveryFormat,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () => onFormatSelected(null),
                ),
              if (!state.searching && state.sheetFilterCount > 0)
                CatchButton(
                  key: const ValueKey<String>('explore-clear-filters'),
                  label: l10n.exploreExploreScreenLabelClearFilters,
                  variant: CatchButtonVariant.secondary,
                  onPressed: filterActions.onClearFilters,
                ),
            ],
          ),
        if (state.status == ExploreStatus.content) ...[
          if (expanded && state.people.isNotEmpty)
            _ExplorePeople(
              people: state.people,
              columns: 2,
              onOpenEvent: onOpenPersonEvent,
              onOpenPerson: onOpenPerson,
              onSeen: onPersonSeen,
            ),
          if (expanded)
            CatchSection(
              title: windowTitle,
              dividers: CatchSectionPlacement.none,
              empty: windowEmpty,
              children: [
                if (state.entries.isNotEmpty)
                  _ExploreEventGrid(
                    label: windowTitle,
                    children: [
                      for (final entry in state.entries)
                        ExploreEventCard(
                          key: ValueKey<String>('explore-event-${entry.id}'),
                          entry: entry,
                          now: now,
                          onTap: () => onOpenEntry(entry),
                        ),
                    ],
                  ),
              ],
            )
          else
            for (final (index, section) in state.sections.indexed) ...[
              CatchSection(
                key: ValueKey<String>('explore-section-${section.kind.name}'),
                title: _sectionTitle(l10n, section.kind, windowTitle),
                dividers: CatchSectionPlacement.none,
                empty: section.kind == ExploreSectionKind.tonight
                    ? (state.format == null
                          ? l10n.exploreTonightEmpty
                          : l10n.exploreTonightEmptyFormat)
                    : windowEmpty,
                children: [
                  // Tonight leads with full-width covers; later days pack
                  // compact cards into a grid.
                  if (section.kind == ExploreSectionKind.tonight)
                    for (final entry in section.entries)
                      ExploreEventCard(
                        key: ValueKey<String>('explore-event-${entry.id}'),
                        entry: entry,
                        now: now,
                        variant: CatchEventCardVariant.cover,
                        onTap: () => onOpenEntry(entry),
                      )
                  else if (section.entries.isNotEmpty)
                    _ExploreEventGrid(
                      label: _sectionTitle(l10n, section.kind, windowTitle),
                      children: [
                        for (final entry in section.entries)
                          ExploreEventCard(
                            key: ValueKey<String>('explore-event-${entry.id}'),
                            entry: entry,
                            now: now,
                            variant: CatchEventCardVariant.compact,
                            onTap: () => onOpenEntry(entry),
                          ),
                      ],
                    ),
                ],
              ),
              if (index == 0 && state.people.isNotEmpty)
                _ExplorePeople(
                  people: state.people,
                  columns: null,
                  onOpenEvent: onOpenPersonEvent,
                  onOpenPerson: onOpenPerson,
                  onSeen: onPersonSeen,
                ),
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
              onPressed: state.isLoadingMore ? null : onLoadMore,
            ),
          if (state.organizers.isNotEmpty)
            _ExploreOrganizers(
              organizers: state.organizers,
              onOpen: onOpenOrganizer,
              onFollow: onFollow,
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

/// Event cards in rows: two across on a phone, three on wider windows, one
/// with large text, each card taking an equal share of the width.
class _ExploreEventGrid extends StatelessWidget {
  const _ExploreEventGrid({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Large text needs the whole width for a card's title.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final columns = largeText
        ? 1
        : CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact
        ? 2
        : 3;
    return LayoutBuilder(
      builder: (context, constraints) => CatchRail(
        label: label,
        wrap: CatchRailMode.always,
        // CatchRail spaces sized items by s3.
        // Floored so rounding never pushes the last card to the next row.
        itemWidth:
            ((constraints.maxWidth - CatchSpacing.s3 * (columns - 1)) / columns)
                .floorToDouble(),
        children: children,
      ),
    );
  }
}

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

/// Cross Paths people beside the events they are going to.
class _ExplorePeople extends StatelessWidget {
  const _ExplorePeople({
    required this.people,
    required this.columns,
    required this.onOpenEvent,
    required this.onOpenPerson,
    required this.onSeen,
  });

  final List<ExploreCrossPathsEntry> people;

  /// Two on a wide window; null stacks them.
  final int? columns;
  final ValueChanged<ExploreCrossPathsEntry>? onOpenEvent;
  final ValueChanged<ExploreCrossPathsEntry>? onOpenPerson;
  final ValueChanged<ExploreCrossPathsEntry>? onSeen;

  @override
  Widget build(BuildContext context) => CatchSection(
    key: const ValueKey<String>('explore-people'),
    dividers: CatchSectionPlacement.none,
    columns: columns,
    children: [
      for (final person in people)
        CrossPathsExploreCard(
          key: ValueKey<String>(
            'explore-person-${person.suggestion.suggestionToken}',
          ),
          suggestion: person.suggestion,
          event: person.item.event,
          onProfileSelected: onOpenPerson == null
              ? null
              : () => onOpenPerson!(person),
          onEventSelected: onOpenEvent == null
              ? null
              : () => onOpenEvent!(person),
          onImpression: onSeen == null ? null : () => onSeen!(person),
        ),
    ],
  );
}

/// Organisers near the viewer: a short list with a link under it that shows
/// the rest in place.
class _ExploreOrganizers extends StatefulWidget {
  const _ExploreOrganizers({
    required this.organizers,
    required this.onOpen,
    required this.onFollow,
  });

  final List<ExploreOrganizerEntry> organizers;
  final ValueChanged<ExploreOrganizerEntry> onOpen;
  final ValueChanged<ExploreOrganizerEntry> onFollow;

  @override
  State<_ExploreOrganizers> createState() => _ExploreOrganizersState();
}

class _ExploreOrganizersState extends State<_ExploreOrganizers> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizers = widget.organizers;
    final shown = _all
        ? organizers
        : organizers.take(exploreOrganizerPreviewCount).toList();
    return CatchStack(
      gap: CatchStackGap.g8,
      align: CatchStackAlign.start,
      children: [
        CatchSection(
          key: const ValueKey<String>('explore-organizers'),
          title: l10n.exploreOrganizersTitle,
          columns: 2,
          children: [
            for (final entry in shown)
              _OrganizerRow(
                entry: entry,
                onOpen: () => widget.onOpen(entry),
                onFollow: () => widget.onFollow(entry),
              ),
          ],
        ),
        // The see-all link sits under the rows it extends.
        if (organizers.length > exploreOrganizerPreviewCount)
          CatchButton.text(
            label: _all
                ? l10n.exploreOrganizersShowFewer
                : l10n.exploreOrganizersShowAll(count: organizers.length),
            onPressed: () => setState(() => _all = !_all),
          ),
      ],
    );
  }
}

String _timeLabel(AppLocalizations l10n, ExploreTimeFilter filter) =>
    switch (filter) {
      ExploreTimeFilter.tonight => l10n.exploreExploreFilterRailLabelTonight,
      ExploreTimeFilter.thisWeek => l10n.exploreExploreFilterRailLabelThisWeek,
      ExploreTimeFilter.nextWeek => l10n.exploreTimeNextWeek,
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

/// One format chip; Everything is the null format.
class _FormatChip extends StatelessWidget {
  const _FormatChip({
    required this.format,
    required this.selected,
    required this.onSelected,
  });

  final CatchFormat? format;
  final bool selected;
  final ValueChanged<CatchFormat?> onSelected;

  @override
  Widget build(BuildContext context) => CatchChip.choice(
    key: ValueKey<String>('explore-format-${format?.name ?? 'all'}'),
    label: exploreFormatLabel(context.l10n, format),
    selected: selected,
    mode: CatchChipMode.single,
    dot: format,
    colourWhenSelected: true,
    onPressed: () => onSelected(format),
  );
}

class _FormatRail extends StatelessWidget {
  const _FormatRail({required this.format, required this.onFormatSelected});

  final CatchFormat? format;
  final ValueChanged<CatchFormat?> onFormatSelected;

  @override
  Widget build(BuildContext context) => CatchRail(
    label: context.l10n.exploreFormatsLabel,
    wrap: CatchRailMode.never,
    children: [
      for (final option in exploreFormatOptions)
        _FormatChip(
          format: option,
          selected: format == option,
          onSelected: onFormatSelected,
        ),
    ],
  );
}

/// The format chips and, at the far end, the time chips: the desktop
/// board's one filter row, wrapping when the window is narrow.
class _ExpandedChips extends StatelessWidget {
  const _ExpandedChips({
    required this.format,
    required this.timeFilter,
    required this.onFormatSelected,
    required this.onTimeSelected,
  });

  final CatchFormat? format;
  final ExploreTimeFilter timeFilter;
  final ValueChanged<CatchFormat?> onFormatSelected;
  final ValueChanged<ExploreTimeFilter> onTimeSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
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
          children: [
            for (final option in exploreFormatOptions)
              _FormatChip(
                format: option,
                selected: format == option,
                onSelected: onFormatSelected,
              ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          children: [
            for (final filter in ExploreTimeFilter.values)
              CatchChip.choice(
                key: ValueKey<String>('explore-time-${filter.name}'),
                label: _timeLabel(l10n, filter),
                selected: timeFilter == filter,
                mode: CatchChipMode.single,
                onPressed: () => onTimeSelected(filter),
              ),
          ],
        ),
      ],
    );
  }
}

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
    organizer.area.trim().toLowerCase(),
  };
  return organizer.tags
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty && !places.contains(tag.toLowerCase()))
      .take(2)
      .toList(growable: false);
}

class _OrganizerRow extends StatelessWidget {
  const _OrganizerRow({
    required this.entry,
    required this.onOpen,
    required this.onFollow,
  });

  final ExploreOrganizerEntry entry;
  final VoidCallback onOpen;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizer = entry.organizer;
    return CatchIndexRow(
      key: ValueKey<String>('explore-organizer-${organizer.id}'),
      title: organizer.name,
      subtitle: _joined([..._organizerTags(organizer), organizer.area]),
      leading: CatchAvatar.system(
        size: CatchAvatarSize.md,
        name: organizer.name,
        imageUrl: organizer.logoPhotoUrl,
      ),
      action: switch (entry.follow) {
        ExploreOrganizerMembershipActionState.hidden => null,
        ExploreOrganizerMembershipActionState.signInGate ||
        ExploreOrganizerMembershipActionState.follow => CatchIndexRowAction(
          label: l10n.exploreFollow,
          onPressed: onFollow,
        ),
        ExploreOrganizerMembershipActionState.following => CatchIndexRowAction(
          label: l10n.exploreFollowing,
          onPressed: onFollow,
        ),
      },
      onTap: onOpen,
    );
  }
}

class _ExploreLoading extends StatelessWidget {
  const _ExploreLoading();

  @override
  Widget build(BuildContext context) {
    const sample = CatchSkeleton.sampleRecordTitle;
    return CatchSkeleton.content(
      child: CatchSection(
        title: CatchSkeleton.sampleDateText,
        dividers: CatchSectionPlacement.none,
        columns: 2,
        children: [
          for (final format in [CatchFormat.games, CatchFormat.run])
            CatchEventCard(
              variant: CatchEventCardVariant.compact,
              title: sample,
              format: format,
              when: CatchSkeleton.sampleTimestampText,
              place: CatchSkeleton.sampleLocationText,
              price: CatchSkeleton.sampleTimestampText,
            ),
        ],
      ),
    );
  }
}
