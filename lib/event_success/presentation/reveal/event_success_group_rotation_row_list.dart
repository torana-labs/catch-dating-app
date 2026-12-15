import 'package:catch_dating_app/contexts/live/domain/event_success_assignment.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_assignment_surface.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_reveal_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

/// The unlocked group rotation: a block per slot with its table and people.
class EventSuccessGroupRotationRowList extends StatelessWidget {
  const EventSuccessGroupRotationRowList({
    super.key,
    required this.slots,
    required this.profilesByUid,
    required this.peersLoading,
  });

  final List<EventSuccessGroupRotationSlot> slots;
  final Map<String, PublicProfile> profilesByUid;
  final bool peersLoading;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (peersLoading) {
      return CatchBadge(
        label: l10n
            .eventSuccessEventSuccessLiveRevealWidgetsLabelLoadingGroupMembers,
        icon: CatchIcons.pending,
      );
    }
    return EventSuccessAssignmentSurface(
      title:
          l10n.eventSuccessEventSuccessLiveRevealWidgetsTitleUnlockedTogether,
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          for (final slot in slots)
            EventSuccessGroupRotationRow(
              slot: slot,
              profilesByUid: profilesByUid,
            ),
        ],
      ),
    );
  }
}

/// One group slot: its label and table, the time, why this group, and who
/// is in it.
class EventSuccessGroupRotationRow extends StatelessWidget {
  const EventSuccessGroupRotationRow({
    super.key,
    required this.slot,
    required this.profilesByUid,
  });

  final EventSuccessGroupRotationSlot slot;
  final Map<String, PublicProfile> profilesByUid;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final timeRange = l10n
        .eventSuccessEventSuccessLiveRevealWidgetsVisiblecopyFormatFormat2(
          format: TimeOfDay.fromDateTime(slot.startsAt).format(context),
          format2: TimeOfDay.fromDateTime(slot.endsAt).format(context),
        );
    final peerNames = slot.peerUids
        .map((uid) => profilesByUid[uid]?.name)
        .whereType<String>()
        .toList(growable: false);
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          align: CatchStackAlign.center,
          children: [
            CatchBadge(
              label: slot.label,
              tone:
                  eventSuccessRevealIsStrongCompatibilitySignal(
                    slot.compatibility,
                  )
                  ? CatchBadgeTone.success
                  : CatchBadgeTone.neutral,
            ),
            CatchBadge(label: slot.unitLabel, icon: CatchIcons.dining),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.g4,
          children: [
            CatchText(timeRange, variant: CatchTextVariant.titleRow),
            CatchText(
              eventSuccessRevealCompatibilityExplanation(slot.compatibility),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
            CatchBadge(
              label: l10n
                  .eventSuccessEventSuccessLiveRevealWidgetsLabelValue1People(
                    value1: slot.peerUids.length + 1,
                  ),
              icon: CatchIcons.people,
            ),
            for (final name in peerNames)
              CatchBadge(label: name, icon: CatchIcons.person),
            if (peerNames.isEmpty)
              CatchBadge(
                label: l10n
                    .eventSuccessEventSuccessLiveRevealWidgetsLabelNamesLoading,
                icon: CatchIcons.pending,
              ),
          ],
        ),
      ],
    );
  }
}
