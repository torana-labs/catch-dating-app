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

/// Removable Explore filters that scroll beneath the pinned time-scope rail.
class ExploreAppliedFilterRail extends StatelessWidget {
  const ExploreAppliedFilterRail({
    super.key,
    required this.filters,
    required this.showJoinedOnly,
    required this.onDistanceFilterSelected,
    required this.onToggleJoinedOnly,
    required this.onToggleHighRatedOnly,
    required this.onToggleActivityTag,
    required this.onToggleArea,
  });

  final ExploreFilterSelection filters;
  final bool showJoinedOnly;
  final ValueChanged<ExploreDistanceFilter>? onDistanceFilterSelected;
  final VoidCallback? onToggleJoinedOnly;
  final VoidCallback? onToggleHighRatedOnly;
  final ValueChanged<String>? onToggleActivityTag;
  final ValueChanged<String>? onToggleArea;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    if (filters.distanceFilter != ExploreDistanceFilter.any) {
      final option = exploreDistanceFilterOptions(
        context.l10n,
      ).firstWhere((candidate) => candidate.value == filters.distanceFilter);
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-distance'),
          label: context.l10n.exploreExploreFilterRailAppliedDistance(
            distance: option.label,
          ),
          onRemove: onDistanceFilterSelected == null
              ? null
              : () => onDistanceFilterSelected!(ExploreDistanceFilter.any),
        ),
      );
    }
    if (showJoinedOnly && filters.joinedOnly) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-joined'),
          label: context.l10n.exploreExploreFilterRailLabelJoinedOrganizers,
          onRemove: onToggleJoinedOnly,
        ),
      );
    }
    if (filters.highRatedOnly) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-rating'),
          label: context.l10n.exploreExploreFilterRailLabelRated45,
          onRemove: onToggleHighRatedOnly,
        ),
      );
    }
    final activityTag = filters.activityTag;
    if (activityTag != null) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-activity'),
          label: _exploreActivityFilterLabel(activityTag),
          onRemove: onToggleActivityTag == null
              ? null
              : () => onToggleActivityTag!(activityTag),
        ),
      );
    }
    final area = filters.area;
    if (area != null) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-area'),
          label: area,
          onRemove: onToggleArea == null ? null : () => onToggleArea!(area),
        ),
      );
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    // The page body sets the gutter, so the chips line up with the format
    // chips above them.
    return CatchRail(
      key: const ValueKey('explore-applied-filter-row'),
      label: context.l10n.exploreExploreFilterRailTitleExploreFilters,
      wrap: CatchRailMode.never,
      children: chips,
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
      subtitle: l10n.exploreExploreFilterRailSubtitleNarrowTheMapAnd,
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
