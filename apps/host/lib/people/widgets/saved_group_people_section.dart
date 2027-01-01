import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The people a saved group holds, under how many there are: those its rules
/// match now, or those picked by hand in the order they were chosen. Someone
/// picked who left the directory keeps their place and says so.
class HostSavedGroupPeopleSection extends StatelessWidget {
  const HostSavedGroupPeopleSection({
    super.key,
    required this.state,
    required this.numbers,
    required this.onOpenPerson,
    required this.onMore,
    required this.onRetry,
  });

  final HostSavedGroupState state;
  final NumberFormat numbers;
  final ValueChanged<HostSavedAudiencePreviewContact> onOpenPerson;
  final VoidCallback onMore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picked = state.handPicked;
    final preview = state.preview;
    final people = picked
        ? state.members
        : preview?.sample
              .map<HostSavedGroupMember>(
                (person) => (
                  contactId: person.contactId,
                  displayName: person.displayName,
                ),
              )
              .toList();
    final failed = state.membersFailed || state.previewFailed;
    final loading = people == null && !failed;
    final count = picked
        ? state.definition!.selectedContactIds.length
        : preview?.matchCount ?? 0;
    final shown = numbers.format(count);
    final section = CatchSection(
      // Nobody knows how many match until they are counted.
      title: picked
          ? l10n.hostPeopleGroupMembers(count: count, people: shown)
          : preview == null && failed
          ? null
          : l10n.hostPeopleGroupMatch(count: count, people: shown),
      empty: picked
          ? l10n.hostPeopleGroupMembersEmpty
          : l10n.hostPeopleGroupMatchEmpty,
      more: failed || state.moreMembers && people != null
          ? CatchSectionMore(
              key: const ValueKey<String>('host-group-members-more'),
              label: failed ? l10n.hostPeopleRetry : l10n.hostPeopleShowMore,
              status: state.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              error: !failed
                  ? null
                  : people != null
                  ? l10n.hostPeopleGroupMembersMoreError
                  : picked
                  ? l10n.hostPeopleGroupMembersError
                  : l10n.hostPeopleGroupCountError,
              onPressed: failed ? onRetry : onMore,
            )
          : null,
      children: [
        for (final (:contactId, :displayName)
            in loading
                ? hostSavedGroupMembersSample
                : people ?? const <HostSavedGroupMember>[])
          CatchPersonRow(
            key: ValueKey<String>('host-group-person-$contactId'),
            name: displayName,
            support: displayName == null
                ? '${l10n.hostPeopleGroupMemberGone} · '
                      '${l10n.hostPeopleGroupMemberGoneBody}'
                : null,
            onTap: displayName == null
                ? null
                : () => onOpenPerson(
                    HostSavedAudiencePreviewContact(
                      contactId: contactId,
                      displayName: displayName,
                    ),
                  ),
          ),
      ],
    );
    return loading ? CatchSkeleton.content(child: section) : section;
  }
}
