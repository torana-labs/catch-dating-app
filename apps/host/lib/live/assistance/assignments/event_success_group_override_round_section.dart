import 'dart:async';

import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_draft.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _OverrideField { groupName }

/// One round's groups: who is in each, who is in none, and what each is
/// called. Tapping a guest puts them in another group.
class EventSuccessGroupOverrideRoundSection extends StatelessWidget {
  const EventSuccessGroupOverrideRoundSection({
    super.key,
    required this.round,
    required this.guests,
    required this.onChanged,
    this.titled = false,
    this.checked = false,
  });

  /// Changed in place; [onChanged] says that it was.
  final GroupOverrideRoundDraft round;
  final List<EventSuccessAssignmentGuest> guests;
  final VoidCallback onChanged;

  /// Says which round it is, where there are several.
  final bool titled;

  /// Shows what is missing, once the host tried to save.
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kicker = titled
        ? l10n.eventSuccessEventSuccessHostOverridesTextRoundValue1(
            value1: round.roundIndex + 1,
          )
        : null;
    final loose = [
      for (final guest in guests)
        if (round.groupOf(guest.uid) == null) guest,
    ];
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        for (final group in round.groups)
          EventSuccessGroupMembersSection(
            kicker: kicker,
            title: group.label,
            guests: [
              for (final guest in guests)
                if (group.memberUids.contains(guest.uid)) guest,
            ],
            empty: l10n
                .eventSuccessEventSuccessHostOverridesVisiblecopyAddAtLeastOne64c0b6,
            onRemove: () {
              round.groups.remove(group);
              onChanged();
            },
            onGuest: (uid) => unawaited(_move(context, uid)),
          ),
        if (loose.isNotEmpty)
          EventSuccessGroupMembersSection(
            kicker: kicker,
            title: l10n.eventAssistanceGroupNone,
            guests: loose,
            onGuest: (uid) => unawaited(_move(context, uid)),
          ),
        CatchSection(
          dividers: CatchSectionPlacement.spaced,
          children: [
            CatchChoiceTile(
              key: ValueKey('overrides.addGroup.${round.roundIndex}'),
              variant: CatchChoiceTileVariant.add,
              title: l10n.eventSuccessEventSuccessHostOverridesLabelAddGroup,
              contractExemption: 'Adds a group; its name and guests are saved.',
              onTap: () {
                round.groups.add(
                  GroupOverrideUnitDraft(
                    label: l10n
                        .eventSuccessEventSuccessHostOverridesLabelGroupValue1(
                          value1: round.groups.length + 1,
                        ),
                    memberUids: [],
                  ),
                );
                onChanged();
              },
            ),
          ],
        ),
        if (round.groups.isNotEmpty)
          CatchFormScope(
            limits: {
              _OverrideField.groupName: CatchContractConstraints
                  .overrideEventSuccessGroupsCallablePayloadRoundsItemsGroupsItemsLabel
                  .limits,
            },
            child: CatchSection(
              kicker: kicker,
              title: l10n.eventSuccessOverridesNames,
              children: [
                for (final (index, group) in round.groups.indexed)
                  CatchTextField(
                    key: ValueKey('overrides.name.${round.roundIndex}.$index'),
                    field: _OverrideField.groupName,
                    label: l10n
                        .eventSuccessEventSuccessHostOverridesLabelGroupValue1(
                          value1: index + 1,
                        ),
                    mode: CatchTextFieldMode.name,
                    value: group.label,
                    error: checked && group.label.trim().isEmpty
                        ? l10n.eventSuccessEventSuccessHostOverridesVisiblecopyNameEveryGroup
                        : null,
                    onChanged: (value) {
                      group.label = value;
                      onChanged();
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _move(BuildContext context, String uid) async {
    final l10n = context.l10n;
    const nowhere = -1;
    final now = round.groupOf(uid);
    final picked = await showCatchSelectionSheet<int>(
      context: context,
      title:
          guests.firstWhere((guest) => guest.uid == uid).name ??
          l10n.eventSuccessEventSuccessHostSharedVisiblecopyAttendee,
      value: now == null ? nowhere : round.groups.indexOf(now),
      items: [
        for (final (index, group) in round.groups.indexed)
          CatchSelectionMenuItem(value: index, label: group.label),
        CatchSelectionMenuItem(
          value: nowhere,
          label: l10n.eventAssistanceGroupNone,
        ),
      ],
    );
    if (picked == null || !context.mounted) return;
    round.move(uid, picked == nowhere ? null : round.groups[picked]);
    onChanged();
  }
}

/// The guests of one group, each of whom can go to another.
class EventSuccessGroupMembersSection extends StatelessWidget {
  const EventSuccessGroupMembersSection({
    super.key,
    required this.title,
    required this.guests,
    required this.onGuest,
    this.kicker,
    this.empty,
    this.onRemove,
  });

  final String title;
  final String? kicker;
  final List<EventSuccessAssignmentGuest> guests;
  final ValueChanged<String> onGuest;
  final String? empty;

  /// Removes the group; its guests are then in none.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => CatchSection(
    kicker: kicker,
    title: title,
    empty: empty,
    action: onRemove == null
        ? null
        : CatchSectionAction(
            label: context
                .l10n
                .eventSuccessEventSuccessHostOverridesTooltipRemoveGroup,
            onPressed: onRemove,
          ),
    children: [
      for (final guest in guests)
        CatchPersonRow(
          key: ValueKey('overrides.guest.${guest.uid}'),
          name: guest.name,
          imageUrl: guest.photoUrl,
          onTap: () => onGuest(guest.uid),
        ),
    ],
  );
}
