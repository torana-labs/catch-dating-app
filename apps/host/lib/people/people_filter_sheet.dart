import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Filter people: whom to show, one choice, the saved groups, which open on
/// their own page, and the people removed from the list. A choice applies as it is tapped; Done only closes the
/// sheet.
class HostPeopleFilterSheet extends StatelessWidget {
  const HostPeopleFilterSheet({
    super.key,
    required this.state,
    required this.onFilter,
    required this.onOpenGroup,
    required this.onOpenRemoved,
    required this.onDone,
  });

  final HostPeopleState state;
  final ValueChanged<HostPeopleFilter> onFilter;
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
          CatchSection(
            kicker: l10n.hostPeopleShowLabel,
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
          if (state.groups.isNotEmpty)
            CatchSection(
              kicker: l10n.hostSavedAudiencesManage,
              children: [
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
              ],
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
