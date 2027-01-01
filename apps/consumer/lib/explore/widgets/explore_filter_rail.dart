// architecture: provider-free
import 'package:catch_consumer_app/explore/explore_filter_logic.dart';
import 'package:catch_consumer_app/explore/explore_filter_state.dart';
import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/device_location.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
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
          onRemove: () =>
              onDistanceFilterSelected?.call(ExploreDistanceFilter.any),
          enabled: onDistanceFilterSelected != null,
        ),
      );
    }
    if (showJoinedOnly && filters.joinedOnly) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-joined'),
          label: context.l10n.exploreExploreFilterRailLabelJoinedOrganizers,
          onRemove: () => onToggleJoinedOnly?.call(),
          enabled: onToggleJoinedOnly != null,
        ),
      );
    }
    if (filters.highRatedOnly) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-rating'),
          label: context.l10n.exploreExploreFilterRailLabelRated45,
          onRemove: () => onToggleHighRatedOnly?.call(),
          enabled: onToggleHighRatedOnly != null,
        ),
      );
    }
    final activityTag = filters.activityTag;
    if (activityTag != null) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-activity'),
          label: _exploreActivityFilterLabel(activityTag),
          onRemove: () => onToggleActivityTag?.call(activityTag),
          enabled: onToggleActivityTag != null,
        ),
      );
    }
    final area = filters.area;
    if (area != null) {
      chips.add(
        CatchChip.removable(
          key: const ValueKey('explore-applied-area'),
          label: area,
          onRemove: () => onToggleArea?.call(area),
          enabled: onToggleArea != null,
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
    this.showJoinedOnly = true,
    this.locationFailure,
    this.onOpenSettings,
  });

  final ExploreFilterSelection filters;
  final ExploreFilterSheetState? state;
  final ValueChanged<ExploreDistanceFilter>? onDistanceFilterSelected;
  final VoidCallback? onToggleJoinedOnly;
  final VoidCallback? onToggleHighRatedOnly;
  final ValueChanged<String>? onToggleActivityTag;
  final ValueChanged<String>? onToggleArea;
  final VoidCallback? onClearFilters;
  final bool showJoinedOnly;

  /// Why the last distance could not be used; it stands over the distances.
  final DeviceLocationFailure? locationFailure;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final sheetState =
        state ??
        ExploreFilterSheetState.from(
          filters: filters,
          sourceOrganizers: const [],
          l10n: context.l10n,
        );

    final locationCopy = switch (locationFailure) {
      final failure? => exploreLocationFailureCopy(context.l10n, failure),
      null => null,
    };
    return CatchSheet.standard(
      title: context.l10n.exploreExploreFilterRailTitleExploreFilters,
      subtitle: context.l10n.exploreExploreFilterRailSubtitleNarrowTheMapAnd,
      footer: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        equal: true,
        children: [
          if (sheetState.activeCount > 0)
            CatchButton(
              label: context.l10n.exploreExploreFilterRailLabelClear,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: onClearFilters,
            ),
          CatchButton(
            label: sheetState.actionLabel,
            status: (sheetState.actionLoading)
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            fullWidth: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchSection(
            title: context.l10n.exploreExploreFilterRailTextDistanceEventsOnly,
            children: [
              if (locationCopy != null)
                CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: locationCopy.message,
                  actions: [
                    if (locationCopy.settings)
                      CatchNoticeAction(
                        label: context
                            .l10n
                            .exploreExploreMapScreenActionOpenSettings,
                        onPressed: onOpenSettings,
                      ),
                  ],
                ),
              Wrap(
                spacing: CatchSpacing.s2,
                runSpacing: CatchSpacing.s2,
                children: [
                  for (final option in sheetState.distanceOptions)
                    CatchChip.selectable(
                      contract: CatchContractConstraints
                          .mobileFormStateExploreDistanceFilter,
                      contractValue: option.value.name,
                      label: option.label,
                      selected: filters.distanceFilter == option.value,
                      enabled: onDistanceFilterSelected != null,
                      onChanged: (_) =>
                          onDistanceFilterSelected?.call(option.value),
                    ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: context.l10n.exploreExploreFilterRailTextOrganizers,
            children: [
              Wrap(
                spacing: CatchSpacing.s2,
                runSpacing: CatchSpacing.s2,
                children: [
                  if (showJoinedOnly)
                    CatchChip.selectable(
                      key: const ValueKey('explore-filter-joined'),
                      contract: CatchContractConstraints
                          .mobileFormStateExploreJoinedOnly,
                      label: context
                          .l10n
                          .exploreExploreFilterRailLabelJoinedOrganizers,
                      selected: filters.joinedOnly,
                      enabled: onToggleJoinedOnly != null,
                      onChanged: (_) => onToggleJoinedOnly?.call(),
                    ),
                  CatchChip.selectable(
                    contract: CatchContractConstraints
                        .mobileFormStateExploreHighRatedOnly,
                    label: context.l10n.exploreExploreFilterRailLabelRated45,
                    selected: filters.highRatedOnly,
                    enabled: onToggleHighRatedOnly != null,
                    onChanged: (_) => onToggleHighRatedOnly?.call(),
                  ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: context.l10n.exploreExploreFilterRailTextActivity,
            children: [
              Wrap(
                spacing: CatchSpacing.s2,
                runSpacing: CatchSpacing.s2,
                children: [
                  for (final kind in primaryBrowseActivityKinds)
                    CatchChip.selectable(
                      contract: CatchContractConstraints
                          .mobileFormStateExploreActivityTag,
                      contractValue: kind.name,
                      label: kind.label,
                      selected: _activityFilterActive(
                        filters.activityTag,
                        kind,
                      ),
                      enabled: onToggleActivityTag != null,
                      onChanged: (_) => onToggleActivityTag?.call(kind.name),
                    ),
                ],
              ),
            ],
          ),
          if (sheetState.areaOptions.isNotEmpty) ...[
            CatchSection(
              title: context.l10n.exploreExploreFilterRailTextArea,
              children: [
                Wrap(
                  spacing: CatchSpacing.s2,
                  runSpacing: CatchSpacing.s2,
                  children: [
                    for (final area in sheetState.areaOptions)
                      CatchChip.selectable(
                        contract:
                            CatchContractConstraints.mobileFormStateExploreArea,
                        contractValue: area,
                        label: area,
                        selected: exploreFilterValuesMatch(filters.area, area),
                        enabled: onToggleArea != null,
                        onChanged: (_) => onToggleArea?.call(area),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

bool _activityFilterActive(String? selected, ActivityKind kind) {
  return exploreFilterValuesMatch(selected, kind.name) ||
      exploreFilterValuesMatch(selected, kind.label);
}
