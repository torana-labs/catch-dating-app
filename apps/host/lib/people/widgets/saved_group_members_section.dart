import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Everyone in a group picked by hand, in the order they were chosen. Someone
/// who left the directory keeps their place and says so.
class HostSavedGroupMembersSection extends StatelessWidget {
  const HostSavedGroupMembersSection({
    super.key,
    required this.members,
    required this.chosen,
    required this.onOpenPerson,
    this.more,
  });

  /// The people read so far.
  final List<HostSavedGroupMember> members;

  /// How many people the group holds, read or not.
  final int chosen;
  final ValueChanged<HostSavedAudiencePreviewContact> onOpenPerson;

  /// Reads the next page, or says why it could not be read.
  final CatchSectionMore? more;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostPeopleGroupMembers(
        count: chosen,
        people: NumberFormat.decimalPattern(
          Localizations.localeOf(context).toLanguageTag(),
        ).format(chosen),
      ),
      empty: l10n.hostPeopleGroupMembersEmpty,
      more: more,
      children: [
        for (final member in members)
          if (member.displayName case final displayName?)
            CatchPersonRow(
              key: ValueKey<String>('host-group-member-${member.contactId}'),
              name: displayName,
              onTap: () => onOpenPerson(
                HostSavedAudiencePreviewContact(
                  contactId: member.contactId,
                  displayName: displayName,
                ),
              ),
            )
          else
            CatchIndexRow(
              key: ValueKey<String>('host-group-member-${member.contactId}'),
              title: l10n.hostPeopleGroupMemberGone,
              subtitle: l10n.hostPeopleGroupMemberGoneBody,
              density: CatchIndexRowSize.compact,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
      ],
    );
  }
}
