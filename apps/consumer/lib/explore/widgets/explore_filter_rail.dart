// architecture: provider-free
import 'package:catch_consumer_app/explore/explore_filter_logic.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The Filters sheet's choices as the applied-filter chips and the empty
/// state's clear action use them.
@immutable
class ExploreFilterActions {
  const ExploreFilterActions({
    required this.showJoinedOnly,
    required this.onTimeSelected,
    required this.onDistanceFilterSelected,
    required this.onToggleJoinedOnly,
    required this.onToggleHighRatedOnly,
    required this.onToggleActivityTag,
    required this.onToggleArea,
    required this.onClearFilters,
  });

  /// Following-only needs an account.
  final bool showJoinedOnly;
  final ValueChanged<ExploreTimeFilter> onTimeSelected;
  final ValueChanged<ExploreDistanceFilter> onDistanceFilterSelected;
  final VoidCallback onToggleJoinedOnly;
  final VoidCallback onToggleHighRatedOnly;
  final ValueChanged<String> onToggleActivityTag;
  final ValueChanged<String> onToggleArea;
  final VoidCallback onClearFilters;
}

/// The stretch of time a filter lists.
String exploreTimeLabel(AppLocalizations l10n, ExploreTimeFilter filter) =>
    switch (filter) {
      ExploreTimeFilter.tonight => l10n.exploreExploreFilterRailLabelTonight,
      ExploreTimeFilter.thisWeek => l10n.exploreExploreFilterRailLabelThisWeek,
      ExploreTimeFilter.nextWeek => l10n.exploreTimeNextWeek,
    };

/// Removable Explore filters that scroll beneath the pinned time-scope rail.
class ExploreAppliedFilterRail extends StatelessWidget {
  const ExploreAppliedFilterRail({
    super.key,
    required this.filters,
    required this.actions,
  });

  final ExploreFilterSelection filters;
  final ExploreFilterActions actions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final distance = exploreDistanceFilterOptions(
      l10n,
    ).firstWhere((option) => option.value == filters.distanceFilter);
    // The page body sets the gutter, so the chips line up with the format
    // chips above them.
    return CatchRail(
      key: const ValueKey('explore-applied-filter-row'),
      label: l10n.exploreExploreFilterRailTitleExploreFilters,
      wrap: CatchRailMode.never,
      children: [
        if (filters.timeFilter != defaultExploreTimeFilter)
          CatchChip.removable(
            key: const ValueKey('explore-applied-time'),
            label: exploreTimeLabel(l10n, filters.timeFilter),
            onRemove: () => actions.onTimeSelected(defaultExploreTimeFilter),
          ),
        if (distance.value != ExploreDistanceFilter.any)
          CatchChip.removable(
            key: const ValueKey('explore-applied-distance'),
            label: l10n.exploreExploreFilterRailAppliedDistance(
              distance: distance.label,
            ),
            onRemove: () =>
                actions.onDistanceFilterSelected(ExploreDistanceFilter.any),
          ),
        if (actions.showJoinedOnly && filters.joinedOnly)
          CatchChip.removable(
            key: const ValueKey('explore-applied-joined'),
            label: l10n.exploreExploreFilterRailLabelJoinedOrganizers,
            onRemove: actions.onToggleJoinedOnly,
          ),
        if (filters.highRatedOnly)
          CatchChip.removable(
            key: const ValueKey('explore-applied-rating'),
            label: l10n.exploreExploreFilterRailLabelRated45,
            onRemove: actions.onToggleHighRatedOnly,
          ),
        if (filters.activityTag case final activityTag?)
          CatchChip.removable(
            key: const ValueKey('explore-applied-activity'),
            label: _exploreActivityFilterLabel(activityTag),
            onRemove: () => actions.onToggleActivityTag(activityTag),
          ),
        if (filters.area case final area?)
          CatchChip.removable(
            key: const ValueKey('explore-applied-area'),
            label: area,
            onRemove: () => actions.onToggleArea(area),
          ),
      ],
    );
  }
}

String _exploreActivityFilterLabel(String selected) {
  for (final kind in primaryBrowseActivityKinds) {
    if (_activityFilterActive(selected, kind)) return kind.label;
  }
  return selected;
}

class ExploreFilterSheet extends StatelessWidget {
  const ExploreFilterSheet({
    super.key,
    this.filters = const ExploreFilterSelection(),
    this.state,
    this.onTimeSelected,
    this.onDistanceFilterSelected,
    this.onToggleJoinedOnly,
    this.onToggleHighRatedOnly,
    this.onToggleActivityTag,
    this.onToggleArea,
    this.onClearFilters,
    this.locationFailure,
    this.onOpenSettings,
    this.showJoinedOnly = true,
  });

  final ExploreFilterSelection filters;
  final ExploreFilterSheetState? state;
  final ValueChanged<ExploreTimeFilter>? onTimeSelected;
  final ValueChanged<ExploreDistanceFilter>? onDistanceFilterSelected;
  final VoidCallback? onToggleJoinedOnly;
  final VoidCallback? onToggleHighRatedOnly;
  final ValueChanged<String>? onToggleActivityTag;
  final ValueChanged<String>? onToggleArea;
  final VoidCallback? onClearFilters;

  /// Why the distance just picked could not be used. It stands at the
  /// distance until the viewer picks again.
  final DeviceLocationFailure? locationFailure;
  final VoidCallback? onOpenSettings;
  final bool showJoinedOnly;

  /// The value of "Any", where nothing is narrowed down.
  static const _any = '';

  @override
  Widget build(BuildContext context) {
    final sheetState =
        state ??
        ExploreFilterSheetState.from(
          filters: filters,
          sourceOrganizers: const [],
          l10n: context.l10n,
        );

    final l10n = context.l10n;
    final activity = primaryBrowseActivityKinds
        .where((kind) => _activityFilterActive(filters.activityTag, kind))
        .firstOrNull;
    final area = sheetState.areaOptions
        .where((area) => exploreFilterValuesMatch(filters.area, area))
        .firstOrNull;
    final any = CatchSelectionMenuItem<String>(
      value: _any,
      label: l10n.exploreExploreScreenStateLabelAny,
    );
    // The filters turn one value on or off: Any turns off the one that is on.
    ValueChanged<String?>? pick(
      ValueChanged<String>? toggle, {
      required String? on,
    }) => toggle == null
        ? null
        : (picked) {
            final value = picked == null || picked == _any ? on : picked;
            if (value != null) toggle(value);
          };
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchChoiceField<ExploreTimeFilter>(
              key: const ValueKey('explore-filter-time'),
              label: l10n.exploreTimesLabel,
              value: filters.timeFilter,
              options: [
                for (final filter in ExploreTimeFilter.values)
                  CatchSelectionMenuItem(
                    value: filter,
                    label: exploreTimeLabel(l10n, filter),
                  ),
              ],
              onChanged: onTimeSelected == null
                  ? null
                  : (picked) =>
                        onTimeSelected!(picked ?? defaultExploreTimeFilter),
            ),
            CatchChoiceField<ExploreDistanceFilter>(
              key: const ValueKey('explore-filter-distance'),
              label: l10n.exploreExploreFilterRailTextDistanceEventsOnly,
              value: filters.distanceFilter,
              options: [
                for (final option in sheetState.distanceOptions)
                  CatchSelectionMenuItem(
                    value: option.value,
                    label: option.label,
                  ),
              ],
              onChanged: onDistanceFilterSelected == null
                  ? null
                  : (picked) => onDistanceFilterSelected!(
                      picked ?? ExploreDistanceFilter.any,
                    ),
            ),
            if (locationFailure case final failure?)
              ExploreLocationNotice(
                failure: failure,
                onOpenSettings: onOpenSettings,
              ),
            CatchChoiceField<String>(
              key: const ValueKey('explore-filter-activity'),
              label: l10n.exploreExploreFilterRailTextActivity,
              value: activity?.name ?? _any,
              options: [
                any,
                for (final kind in primaryBrowseActivityKinds)
                  CatchSelectionMenuItem(value: kind.name, label: kind.label),
              ],
              onChanged: pick(onToggleActivityTag, on: activity?.name),
            ),
            if (sheetState.areaOptions.isNotEmpty)
              CatchChoiceField<String>(
                key: const ValueKey('explore-filter-area'),
                label: l10n.exploreExploreFilterRailTextArea,
                value: area ?? _any,
                options: [
                  any,
                  for (final area in sheetState.areaOptions)
                    CatchSelectionMenuItem(value: area, label: area),
                ],
                onChanged: pick(onToggleArea, on: area),
              ),
          ],
        ),
        CatchSection(
          title: l10n.exploreExploreFilterRailTextOrganizers,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchRail(
              label: l10n.exploreExploreFilterRailTextOrganizers,
              wrap: CatchRailMode.always,
              children: [
                if (showJoinedOnly)
                  CatchChip.selectable(
                    key: const ValueKey('explore-filter-joined'),
                    label: l10n.exploreExploreFilterRailLabelJoinedOrganizers,
                    selected: filters.joinedOnly,
                    onChanged: onToggleJoinedOnly == null
                        ? null
                        : (_) => onToggleJoinedOnly!(),
                  ),
                CatchChip.selectable(
                  label: l10n.exploreExploreFilterRailLabelRated45,
                  selected: filters.highRatedOnly,
                  onChanged: onToggleHighRatedOnly == null
                      ? null
                      : (_) => onToggleHighRatedOnly!(),
                ),
              ],
            ),
          ],
        ),
      ],
      title: l10n.exploreExploreFilterRailTitleExploreFilters,
      action: sheetState.activeCount == 0
          ? null
          : CatchSectionAction(
              label: l10n.exploreExploreFilterRailLabelClear,
              onPressed: onClearFilters,
            ),
      primary: CatchDockAction(
        // It only closes the sheet, so it never counts as busy: a busy button
        // would lock the filters over it while the events load.
        label: sheetState.actionLabel,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

bool _activityFilterActive(String? selected, ActivityKind kind) {
  return exploreFilterValuesMatch(selected, kind.name) ||
      exploreFilterValuesMatch(selected, kind.label);
}

/// Why the distance someone chose couldn't be set.
class ExploreLocationNotice extends StatelessWidget {
  const ExploreLocationNotice({
    super.key,
    required this.failure,
    required this.onOpenSettings,
  });

  final DeviceLocationFailure failure;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    tone: CatchNoticeTone.danger,
    body: exploreLocationFailureMessage(context.l10n, failure),
    actions: [
      if (exploreLocationNeedsSettings(failure))
        CatchNoticeAction(
          label: context.l10n.exploreExploreMapScreenActionOpenSettings,
          onPressed: onOpenSettings,
        ),
    ],
  );
}
