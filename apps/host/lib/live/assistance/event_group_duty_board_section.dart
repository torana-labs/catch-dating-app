import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_sweep_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One group for the person who looks after it: where it is heading, the
/// records their duty lets them make, and its checked-in guests.
///
/// Every record opens the host console's own sheet, reading as staff
/// ([EventAssistanceGroupScope.asStaff]); the server checks the duty again.
class EventGroupDutyBoardSection extends StatelessWidget {
  const EventGroupDutyBoardSection({
    super.key,
    required this.group,
    required this.eventEndsAt,
  });

  final EventGroupDuty group;
  final DateTime eventEndsAt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = group.label ?? l10n.eventAssistanceMovementEveryone;
    final checkpoint = group.checkpoint;
    final sweeps = group.guests.any((guest) => guest.visit != null);
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        CatchSection(
          title: label,
          children: [
            CatchStack(
              children: [
                CatchText(
                  l10n.staffGroupsUntil(
                    duty: assistanceGroupDutyLabel(l10n, group.duty),
                    time: AppTimeFormatters.time(
                      DateTime.fromMillisecondsSinceEpoch(group.validUntil),
                    ),
                  ),
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                if (group.progress.destinations.isNotEmpty)
                  CatchText(_destination(l10n, group.progress)),
                if (group.progress.destinations.isNotEmpty &&
                    group.allows(AssistanceGroupPermission.confirmDeparture))
                  CatchButton(
                    label: l10n.eventAssistanceDepartureTitle,
                    fullWidth: true,
                    onPressed: () => showCatchBottomSheet<void>(
                      context: context,
                      builder: (_) => EventAssistanceDepartureSheet(
                        scope: group.scope,
                        eventEnd: eventEndsAt,
                        groupLabel: label,
                        staffGuests: [
                          for (final guest in group.guests)
                            (id: guest.attendeeId, name: guest.displayName),
                        ],
                      ),
                    ),
                  ),
                if (checkpoint != null &&
                    group.allows(AssistanceGroupPermission.recordCheckpoint))
                  CatchButton(
                    label: l10n.eventAssistanceCheckpointTitle,
                    variant: CatchButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: () => showCatchBottomSheet<void>(
                      context: context,
                      builder: (_) => EventAssistanceCheckpointSheet(
                        scope: checkpoint.scope,
                        groupLabel: label,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (sweeps)
          EventAssistanceSweepSection(
            inGroup: true,
            guests: [
              for (final guest in group.guests)
                if (guest.visit case final visit?)
                  EventAssistanceSweepGuest(
                    id: guest.attendeeId,
                    name: guest.displayName,
                    disposition: visit.disposition,
                  ),
            ],
            onReview:
                group.allows(AssistanceGroupPermission.resolveAccountability)
                ? (id) => _review(context, id)
                : null,
          )
        else
          CatchSection(
            title: group.guests.isEmpty
                ? l10n.hostLiveViewGuests
                : l10n.staffGroupsGuests(count: group.guests.length),
            whenEmpty: CatchEmptyReason.fillsItself(
              title: l10n.emptyGroupsSweepTitle,
            ),
            children: [
              for (final guest in group.guests)
                CatchIndexRow(
                  key: ValueKey('duty.guest.${guest.attendeeId}'),
                  title: guest.displayName,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
      ],
    );
  }

  void _review(BuildContext context, String attendeeId) {
    final guest = group.guests.firstWhere((g) => g.attendeeId == attendeeId);
    showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventAssistanceVisitSheet(
        scope: guest.visit!.scope,
        guestName: guest.displayName,
      ),
    );
  }
}

String _destination(
  AppLocalizations l10n,
  EventAssistanceGroupProgressView progress,
) {
  final target = progress.progress?.destination;
  if (target == null) return l10n.eventAssistanceDepartureUnrecorded;
  final destination = progress.destinations
      .where((option) => option.target == target)
      .firstOrNull;
  return destination == null ||
          progress.freshness == AssistanceProgressFreshness.sourceChanged
      ? l10n.eventAssistanceDepartureSourceChanged
      : l10n.staffGroupsDestination(place: destination.label);
}
