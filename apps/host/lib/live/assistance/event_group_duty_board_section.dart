import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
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
    final visited = [
      for (final guest in group.guests)
        if (guest.visit != null) guest,
    ];
    final sweeps = visited.isNotEmpty;
    return CatchSection(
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
        if (sweeps)
          CatchStack(
            gap: CatchStackGap.g2,
            children: [
              CatchText(
                l10n.eventSuccessAccountabilityTitle,
                variant: CatchTextVariant.titleRow,
              ),
              CatchText(
                l10n.eventSuccessAccountabilityProgress(
                  resolved: group.guests
                      .where(
                        (guest) => switch (guest.visit?.disposition) {
                          null || AssistanceVisitDisposition.unresolved =>
                            false,
                          _ => true,
                        },
                      )
                      .length,
                  total: visited.length,
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
                numeric: true,
              ),
            ],
          )
        else
          CatchText(
            l10n.staffGroupsGuests(count: group.guests.length),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        for (final guest in sweeps ? visited : group.guests)
          CatchPersonRow(
            key: ValueKey('duty.guest.${guest.attendeeId}'),
            name: guest.displayName,
            support: switch (guest.visit) {
              final visit? => assistanceVisitLabel(l10n, visit.disposition),
              null => null,
            },
            onTap:
                guest.visit != null &&
                    group.allows(AssistanceGroupPermission.resolveAccountability)
                ? () => _review(context, guest.attendeeId)
                : null,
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
