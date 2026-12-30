import 'package:catch_consumer_app/companion/reveal/event_success_assignment_surface.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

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
    final filled = CatchFilled.of(slots);
    if (filled == null) return const SizedBox.shrink();
    // Times and tables are known; who it is with is still on its way.
    return CatchSkeleton.content(
      enabled: peersLoading,
      child: EventSuccessAssignmentSurface(
        title:
            l10n.eventSuccessEventSuccessLiveRevealWidgetsTitleUnlockedTogether,
        child: CatchSection(
          children: [
            for (final slot in filled)
              EventSuccessRotationRow(
                slot: slot,
                peerName:
                    profilesByUid[slot.peerUid]?.name ??
                    l10n.eventSuccessEventSuccessLiveRevealWidgetsVisiblecopyPartner,
              ),
          ],
        ),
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
      onTap: null,
      end: const CatchRowEnd.none(),
    );
  }
}
