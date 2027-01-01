import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Filter people: whom to show, one choice; the organizer's tags and the
/// other things to narrow by, any number of them; the saved groups, which
/// open on their own page, after a row that saves the filters in use as one
/// more; and the people removed from the list. A choice applies as it is
/// tapped; Done only closes the sheet.
class HostPeopleFilterSheet extends StatelessWidget {
  const HostPeopleFilterSheet({
    super.key,
    required this.state,
    required this.onFilter,
    required this.onMore,
    required this.onTag,
    required this.onReset,
    required this.onSaveAsGroup,
    required this.onOpenGroup,
    required this.onOpenRemoved,
    required this.onDone,
  });

  final HostPeopleState state;
  final ValueChanged<HostPeopleFilter> onFilter;

  /// Turns one of the other segments on or off.
  final ValueChanged<HostAudienceSegment> onMore;

  /// Turns a tag on or off, by its id.
  final ValueChanged<String> onTag;

  /// Takes every filter off.
  final VoidCallback onReset;

  /// Names the filters in use and saves them as a group.
  final VoidCallback onSaveAsGroup;
  final ValueChanged<HostPeopleGroup> onOpenGroup;
  final VoidCallback onOpenRemoved;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    String? people(int? count) => count == null
        ? null
        : l10n.hostPeopleGroupMembers(
            count: count,
            people: numbers.format(count),
          );
    return CatchSheet.sections(
      [
        CatchSection(
          title: l10n.hostPeopleShowLabel,
          children: [
            for (final option in state.filters)
              CatchMenuRow<HostPeopleFilter>.sheet(
                key: ValueKey<String>(
                  'host-people-filter-${option.filter.name}',
                ),
                item: CatchMenuItem<HostPeopleFilter>(
                  value: option.filter,
                  label: hostPeopleFilterLabel(l10n, option.filter),
                  sublabel: people(option.count),
                  selected: option.filter == state.filter,
                  variant: CatchMenuItemVariant.choice,
                ),
                onSelected: (value, _) => onFilter(value),
              ),
          ],
        ),
        if (state.tags.isNotEmpty)
          CatchSection(
            title: l10n.hostPeopleFilterTags,
            note: l10n.hostPeopleFilterTagsBody,
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                wrap: true,
                children: [
                  for (final tag in state.tags)
                    CatchChip.choice(
                      key: ValueKey<String>('host-people-tag-${tag.tagId}'),
                      label: tag.label,
                      selected: state.tagIds.contains(tag.tagId),
                      mode: CatchChipMode.multiple,
                      onPressed: () => onTag(tag.tagId),
                    ),
                ],
              ),
            ],
          ),
        for (final MapEntry(key: group, value: segments)
            in state.offered.entries)
          CatchSection(
            title: hostPeopleFilterGroupLabel(l10n, group),
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                wrap: true,
                children: [
                  for (final segment in segments)
                    CatchChip.choice(
                      key: ValueKey<String>('host-people-more-${segment.name}'),
                      label: hostPeopleSegmentLabel(l10n, segment),
                      count: state.moreCounts[segment],
                      selected: state.more.contains(segment),
                      mode: CatchChipMode.multiple,
                      onPressed: () => onMore(segment),
                    ),
                ],
              ),
            ],
          ),
        if (state.groups.isNotEmpty || state.filtersOn > 0)
          CatchSection(
            title: l10n.hostSavedAudiencesManage,
            children: [
              if (state.filtersOn > 0)
                CatchLinkRow(
                  key: const ValueKey<String>('host-people-save-group'),
                  title: l10n.hostPeopleSaveFilters,
                  support: hostPeopleFiltersLabel(l10n, state),
                  onTap: onSaveAsGroup,
                ),
              for (final group in state.groups)
                CatchLinkRow(
                  key: ValueKey<String>(
                    'host-people-group-${group.audienceId}',
                  ),
                  title: group.name,
                  support: people(group.count),
                  onTap: () => onOpenGroup(group),
                ),
            ],
          ),
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-people-removed'),
              title: l10n.hostPeopleRemovedTitle,
              onTap: onOpenRemoved,
            ),
          ],
        ),
      ],
      title: l10n.hostMessagesFilter,
      action: state.filtersOn == 0
          ? null
          : CatchSectionAction(
              label: l10n.hostFiltersResetAll,
              onPressed: onReset,
            ),
      secondary: CatchDockAction(
        key: const ValueKey<String>('host-people-filter-done'),
        label: l10n.hostMessagesFilterDone,
        onPressed: onDone,
      ),
    );
  }
}
