import 'package:catch_dating_app/event_success/presentation/assignments/event_success_group_override_draft.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

class EventSuccessGroupOverrideRoundSection extends StatelessWidget {
  const EventSuccessGroupOverrideRoundSection({
    super.key,
    required this.round,
    required this.participantUids,
    required this.participantLabel,
    required this.onChanged,
    required this.onAddGroup,
    required this.onRemoveGroup,
    required this.onAddMember,
    required this.onRemoveMember,
  });

  final GroupOverrideRoundDraft round;
  final List<String> participantUids;
  final String Function(String uid) participantLabel;
  final VoidCallback onChanged;
  final VoidCallback onAddGroup;
  final ValueChanged<GroupOverrideUnitDraft> onRemoveGroup;
  final ValueChanged<GroupOverrideUnitDraft> onAddMember;
  final void Function(GroupOverrideUnitDraft group, String? memberUid)
  onRemoveMember;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSurface(
      padding: CatchSurfacePadding.md,
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchText(
            l10n.eventSuccessEventSuccessHostOverridesTextRoundValue1(
              value1: round.roundIndex + 1,
            ),
            variant: CatchTextVariant.titleBar,
          ),
          if (round.groups.isEmpty)
            CatchText(
              l10n.eventSuccessEventSuccessHostOverridesTextNoGroupsInThis,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            )
          else
            for (final group in round.groups)
              EventSuccessGroupOverrideFieldLanes(
                group: group,
                participantUids: participantUids,
                participantLabel: participantLabel,
                onChanged: onChanged,
                onAddMember: () => onAddMember(group),
                onRemoveGroup: () => onRemoveGroup(group),
                onRemoveMember: (memberUid) => onRemoveMember(group, memberUid),
              ),
          CatchButton(
            label: l10n.eventSuccessEventSuccessHostOverridesLabelAddGroup,
            leading: CatchIcon(CatchIcons.add, size: CatchIconSize.md),
            size: CatchButtonSize.md,
            variant: CatchButtonVariant.secondary,
            onPressed: onAddGroup,
          ),
        ],
      ),
    );
  }
}

class EventSuccessGroupOverrideFieldLanes extends StatelessWidget {
  const EventSuccessGroupOverrideFieldLanes({
    super.key,
    required this.group,
    required this.participantUids,
    required this.participantLabel,
    required this.onChanged,
    required this.onAddMember,
    required this.onRemoveGroup,
    required this.onRemoveMember,
  });

  final GroupOverrideUnitDraft group;
  final List<String> participantUids;
  final String Function(String uid) participantLabel;
  final VoidCallback onChanged;
  final VoidCallback onAddMember;
  final VoidCallback onRemoveGroup;
  final ValueChanged<String?> onRemoveMember;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          align: CatchStackAlign.start,
          children: [
            Expanded(
              child: CatchFieldLanes.single(
                child: CatchField.input(
                  copy: catchFieldCopy(l10n),
                  title:
                      l10n.eventSuccessEventSuccessHostOverridesTitleGroupLabel,
                  contract: CatchContractConstraints
                      .overrideEventSuccessGroupsCallablePayloadRoundsItemsGroupsItemsLabel,
                  initialValue: group.label,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (value) {
                    group.label = value;
                    onChanged();
                  },
                ),
              ),
            ),
            CatchIconAction.icon(
              tooltip:
                  l10n.eventSuccessEventSuccessHostOverridesTooltipRemoveGroup,
              icon: CatchIcons.delete,
              onPressed: onRemoveGroup,
            ),
          ],
        ),
        for (
          var memberIndex = 0;
          memberIndex < group.memberUids.length;
          memberIndex++
        )
          EventSuccessGroupMemberField(
            value: group.memberUids[memberIndex],
            participantUids: participantUids,
            participantLabel: participantLabel,
            onChanged: (value) {
              group.memberUids[memberIndex] = value;
              onChanged();
            },
            onRemove: () => onRemoveMember(group.memberUids[memberIndex]),
          ),
        CatchButton(
          label: l10n.eventSuccessEventSuccessHostOverridesLabelAddAttendee,
          leading: CatchIcon(CatchIcons.addPerson, size: CatchIconSize.md),
          size: CatchButtonSize.md,
          variant: CatchButtonVariant.secondary,
          onPressed: onAddMember,
        ),
      ],
    );
  }
}

class EventSuccessGroupMemberField extends StatelessWidget {
  const EventSuccessGroupMemberField({
    super.key,
    required this.value,
    required this.participantUids,
    required this.participantLabel,
    required this.onChanged,
    required this.onRemove,
  });

  final String? value;
  final List<String> participantUids;
  final String Function(String uid) participantLabel;
  final ValueChanged<String?> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      align: CatchStackAlign.center,
      children: [
        Expanded(
          child: CatchFieldLanes.single(
            child: CatchField<String>.select(
              copy: catchFieldCopy(context.l10n),
              title: context
                  .l10n
                  .eventSuccessEventSuccessHostOverridesTitleGroupAttendee,
              contract: CatchContractConstraints
                  .overrideEventSuccessGroupsCallablePayloadRoundsItemsGroupsItemsParticipantUidsItems,
              contractValueBuilder: (value) => value,
              values: participantUids,
              value: value,
              itemLabelBuilder: participantLabel,
              hintText: context
                  .l10n
                  .eventSuccessEventSuccessHostOverridesHinttextAttendee,
              showLabel: false,
              onChanged: onChanged,
            ),
          ),
        ),
        CatchIconAction.icon(
          tooltip: context
              .l10n
              .eventSuccessEventSuccessHostOverridesTooltipRemoveAttendee,
          icon: CatchIcons.close,
          onPressed: onRemove,
        ),
      ],
    );
  }
}
