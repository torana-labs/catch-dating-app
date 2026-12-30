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
    return CatchSheet.standard(
      title: l10n.hostMessagesFilter,
      trailing: state.filtersOn == 0
          ? null
          : CatchButton(
              key: const ValueKey<String>('host-people-filter-reset'),
              label: l10n.hostFiltersResetAll,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              onPressed: onReset,
            ),
      pinFooter: true,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-people-filter-done'),
        label: l10n.hostMessagesFilterDone,
        role: CatchButtonEmphasis.commit,
        onPressed: onDone,
      ),
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          if (CatchFilled.of(state.filters) case final filters?)
            CatchSection(
              kicker: l10n.hostPeopleShowLabel,
              children: [
                for (final option in filters)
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
          if (CatchFilled.of(state.tags) case final tags?)
            CatchSection(
              kicker: l10n.hostPeopleFilterTags,
              note: l10n.hostPeopleFilterTagsBody,
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  wrap: true,
                  children: [
                    for (final tag in tags)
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
              kicker: hostPeopleFilterGroupLabel(l10n, group),
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  wrap: true,
                  children: [
                    for (final segment in segments)
                      CatchChip.choice(
                        key: ValueKey<String>(
                          'host-people-more-${segment.name}',
                        ),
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
          if (CatchFilled.of([
                if (state.filtersOn > 0)
                  CatchMenuRow<Null>.sheet(
                    key: const ValueKey<String>('host-people-save-group'),
                    item: CatchMenuItem<Null>(
                      value: null,
                      label: l10n.hostPeopleSaveFilters,
                      sublabel: hostPeopleFiltersLabel(l10n, state),
                    ),
                    onSelected: (_, _) => onSaveAsGroup(),
                  ),
                // The same sheet row as the choices above, so the two lists
                // read as one menu; a group is an action, never checked.
                for (final group in state.groups)
                  CatchMenuRow<HostPeopleGroup>.sheet(
                    key: ValueKey<String>(
                      'host-people-group-${group.audienceId}',
                    ),
                    item: CatchMenuItem<HostPeopleGroup>(
                      value: group,
                      label: group.name,
                      sublabel: people(group.count),
                    ),
                    onSelected: (value, _) => onOpenGroup(value),
                  ),
              ])
              case final rows?)
            CatchSection(
              kicker: l10n.hostSavedAudiencesManage,
              children: [...rows],
            ),
          CatchSection(
            children: [
              CatchMenuRow<Null>.sheet(
                key: const ValueKey<String>('host-people-removed'),
                item: CatchMenuItem<Null>(
                  value: null,
                  label: l10n.hostPeopleRemovedTitle,
                ),
                onSelected: (_, _) => onOpenRemoved(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
