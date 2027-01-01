import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A saved group in board order: the rule tile (Went to, the filters and tags,
/// At least N times, In the last N days), how many people match with the first few, and the
/// name field while the group is new. A hand-picked group lists everyone
/// in it instead, a page at a time, with Show more under the list.
class HostSavedGroupBody extends StatelessWidget {
  const HostSavedGroupBody({
    super.key,
    required this.state,
    required this.atLeast,
    required this.onAtLeast,
    required this.onOpenPerson,
    required this.onRetry,
    this.onMoreMembers,
    this.name,
    this.busy = false,
  });

  final HostSavedGroupState state;

  /// The draft's At least value; 0 when the group has no such rule.
  final int atLeast;
  final ValueChanged<int> onAtLeast;
  final ValueChanged<HostSavedAudiencePreviewContact> onOpenPerson;
  final VoidCallback onRetry;

  /// Lists the next page of a hand-picked group's people.
  final VoidCallback? onMoreMembers;

  /// The new group's name field; null for a saved group.
  final TextEditingController? name;

  /// A save or delete is on its way.
  final bool busy;

  /// The stepper's range.
  static const int fewest = 1;
  static const int most = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    List<Widget> sections(HostSavedGroupState state, int atLeast) {
      final numbers = NumberFormat.decimalPattern(
        Localizations.localeOf(context).toLanguageTag(),
      );
      final eventTitle = state.eventTitle;
      final within = state.withinDays;
      // A group made without this rule says so, rather than showing one that
      // is not there.
      final canBeUnset = state.audience != null && state.atLeast == null;
      final rules = CatchSurface(
        child: CatchStack(
          gap: CatchStackGap.g4,
          children: [
            CatchText(
              l10n.hostPeopleGroupPeopleWho,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
            ),
            if (state.handPicked)
              CatchIndexRow(
                title: l10n.hostPeopleGroupHandPicked,
                end: CatchRowEnd.value(
                  state.definition == null
                      ? null
                      : numbers.format(
                          state.definition!.selectedContactIds.length,
                        ),
                ),
                onTap: null,
              )
            else ...[
              if (state.attendedEventId != null)
                CatchIndexRow(
                  title: l10n.hostPeopleGroupWentTo,
                  end: CatchRowEnd.value(
                    eventTitle ?? l10n.hostPeopleGroupAnEvent,
                  ),
                  onTap: null,
                ),
              for (final rule in state.filterRules) ...[
                if (rule.tagIds.isNotEmpty)
                  CatchIndexRow(
                    title: l10n.hostPeopleFilterTags,
                    subtitle: hostPeopleAnyOf(l10n, [
                      for (final id in rule.tagIds)
                        if (state.tagLabels case final labels?)
                          labels[id] ?? l10n.hostPeopleGroupTagGone
                        else
                          '…',
                    ]),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
                for (final group in HostAudienceFilterGroup.values)
                  if (group.segments.where(rule.segments.contains)
                      case final chosen when chosen.isNotEmpty)
                    CatchIndexRow(
                      title: hostPeopleFilterGroupLabel(l10n, group),
                      subtitle: hostPeopleAnyOf(l10n, [
                        for (final segment in chosen)
                          hostPeopleSegmentLabel(l10n, segment),
                      ]),
                      onTap: null,
                      end: const CatchRowEnd.none(),
                    ),
              ],
              CatchIndexRow(
                key: const ValueKey<String>('host-group-at-least'),
                title: l10n.hostPeopleGroupAtLeast,
                end: CatchRowEnd.control(
                  CatchStepper(
                    value: atLeast,
                    min: canBeUnset ? 0 : fewest,
                    max: most,
                    enabled: !busy,
                    decreaseSemanticLabel: l10n.hostPeopleGroupFewer,
                    increaseSemanticLabel: l10n.hostPeopleGroupMore,
                    valueLabelBuilder: (value) =>
                        l10n.hostPeopleGroupTimes(count: value.toInt()),
                    onChanged: (value) => onAtLeast(value.toInt()),
                  ),
                ),
                onTap: null,
              ),
              if (within != null)
                CatchIndexRow(
                  title: l10n.hostPeopleGroupInTheLast,
                  end: CatchRowEnd.value(
                    l10n.hostPeopleGroupDays(count: within),
                  ),
                  onTap: null,
                ),
              if (state.otherRules > 0)
                CatchIndexRow(
                  title: l10n.hostPeopleGroupOtherRules(
                    count: state.otherRules,
                  ),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ],
        ),
      );
      final chosenCount = state.definition?.selectedContactIds.length ?? 0;

      final members = state.members;
      final more = onMoreMembers;
      Widget memberList(List<HostSavedGroupMember> members) => CatchStack(
        gap: CatchStackGap.g8,
        children: [
          CatchSection(
            title: l10n.hostPeopleGroupMembers(
              count: chosenCount,
              people: numbers.format(chosenCount),
            ),
            empty: l10n.hostPeopleGroupMembersEmpty,
            children: [
              for (final member in members)
                if (member.displayName case final displayName?)
                  CatchPersonRow(
                    key: ValueKey<String>(
                      'host-group-member-${member.contactId}',
                    ),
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
                    key: ValueKey<String>(
                      'host-group-member-${member.contactId}',
                    ),
                    title: l10n.hostPeopleGroupMemberGone,
                    subtitle: l10n.hostPeopleGroupMemberGoneBody,
                    density: CatchIndexRowSize.compact,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
            ],
          ),
          if (state.membersFailed)
            CatchText(
              l10n.hostPeopleGroupMembersMoreError,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.danger,
            ),
          if (state.moreMembers || state.membersFailed)
            CatchButton(
              key: const ValueKey<String>('host-group-members-more'),
              label: state.membersFailed
                  ? l10n.hostPeopleRetry
                  : l10n.hostPeopleShowMore,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              onPressed: state.membersFailed ? onRetry : more,
            ),
        ],
      );
      Widget matchList(HostSavedAudiencePreview preview) => CatchSection(
        title: l10n.hostPeopleGroupMatch(
          count: preview.matchCount,
          people: numbers.format(preview.matchCount),
        ),
        empty: l10n.hostPeopleGroupMatchEmpty,
        children: [
          for (final person in preview.sample)
            CatchPersonRow(
              key: ValueKey<String>('host-group-person-${person.contactId}'),
              name: person.displayName,
              onTap: () => onOpenPerson(person),
            ),
        ],
      );
      final preview = state.preview;
      final Widget? match = state.audience == null
          ? null
          : state.handPicked
          ? members != null
                ? memberList(members)
                : state.membersFailed
                ? CatchErrorState(
                    title: l10n.hostPeopleGroupMembersError,
                    message: l10n.hostPeopleGroupCountErrorBody,
                    retryLabel: l10n.hostPeopleRetry,
                    onRetry: onRetry,
                    mode: CatchErrorStateMode.inline,
                  )
                : CatchSkeleton.content(
                    child: memberList(hostSavedGroupMembersSample),
                  )
          : preview != null
          ? matchList(preview)
          : state.previewFailed
          ? CatchErrorState(
              title: l10n.hostPeopleGroupCountError,
              message: l10n.hostPeopleGroupCountErrorBody,
              retryLabel: l10n.hostPeopleRetry,
              onRetry: onRetry,
              mode: CatchErrorStateMode.inline,
            )
          : CatchSkeleton.content(
              child: matchList(hostSavedGroupPreviewSample),
            );
      final nameField = name;
      return [
        if (nameField != null)
          CatchFieldLanes.single(
            child: CatchField.input(
              key: const ValueKey<String>('host-group-name'),
              copy: catchFieldCopy(l10n),
              title: l10n.hostPeopleGroupName,
              contractExemption: 'Saved group name the host types.',
              controller: nameField,
              placeholder: l10n.hostPeopleGroupNamePlaceholder,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
        rules,
        ?match,
      ];
    }

    return CatchDataBody<HostSavedGroupState>(
      data: switch (state.status) {
        HostSavedGroupStatus.loading => const CatchData.loading(),
        HostSavedGroupStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostPeopleGroupErrorTitle,
            message: l10n.hostPeopleGroupErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
          ),
        ),
        HostSavedGroupStatus.ready => CatchData.ready(state),
      },
      sample: hostSavedGroupSample,
      sectionsBuilder: (shown) => sections(
        shown,
        state.status == HostSavedGroupStatus.ready ? atLeast : shown.atLeast!,
      ),
    );
  }
}
