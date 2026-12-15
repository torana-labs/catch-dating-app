import 'package:catch_dating_app/contexts/live/domain/event_success_assignment.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_assignment_surface.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_reveal_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';

/// The unlocked one-to-one rotation: a row per slot, its time and partner.
class EventSuccessRotationRowList extends StatelessWidget {
  const EventSuccessRotationRowList({
    super.key,
    required this.slots,
    required this.profilesByUid,
    required this.peersLoading,
  });

  final List<EventSuccessRotationSlot> slots;
  final Map<String, PublicProfile> profilesByUid;
  final bool peersLoading;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (peersLoading) {
      return CatchBadge(
        label:
            l10n.eventSuccessEventSuccessLiveRevealWidgetsLabelLoadingPartners,
        icon: CatchIcons.pending,
      );
    }
    return EventSuccessAssignmentSurface(
      title:
          l10n.eventSuccessEventSuccessLiveRevealWidgetsTitleUnlockedTogether,
      child: CatchSection(
        children: [
          for (final slot in slots)
            EventSuccessRotationRow(
              slot: slot,
              peerName:
                  profilesByUid[slot.peerUid]?.name ??
                  l10n.eventSuccessEventSuccessLiveRevealWidgetsVisiblecopyPartner,
            ),
        ],
      ),
    );
  }
}

/// One rotation slot: when, with whom, and why the pairing was made.
class EventSuccessRotationRow extends StatelessWidget {
  const EventSuccessRotationRow({
    super.key,
    required this.slot,
    required this.peerName,
  });

  final EventSuccessRotationSlot slot;
  final String peerName;

  @override
  Widget build(BuildContext context) {
    final timeRange = context.l10n
        .eventSuccessEventSuccessLiveRevealWidgetsVisiblecopyFormatFormat2(
          format: TimeOfDay.fromDateTime(slot.startsAt).format(context),
          format2: TimeOfDay.fromDateTime(slot.endsAt).format(context),
        );
    return CatchIndexRow(
      title: context.l10n
          .eventSuccessEventSuccessLiveRevealWidgetsTextTimerangePeername(
            timeRange: timeRange,
            peerName: peerName,
          ),
      titleMaxLines: 2,
      subtitle: eventSuccessRevealCompatibilityExplanation(slot.compatibility),
      badge: CatchIndexRowBadge(
        label: slot.label,
        tone: eventSuccessRevealIsStrongCompatibilitySignal(slot.compatibility)
            ? CatchBadgeTone.success
            : CatchBadgeTone.neutral,
      ),
      density: CatchIndexRowSize.regular,
      onTap: null,
    );
  }
}
