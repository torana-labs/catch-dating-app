import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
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
    final destination = group.progress.destinations.isEmpty
        ? null
        : _destination(l10n, group.progress);
    final leaves =
        destination != null &&
        group.allows(AssistanceGroupPermission.confirmDeparture);
    final until = l10n.staffGroupsUntil(
      duty: assistanceGroupDutyLabel(l10n, group.duty),
      time: AppTimeFormatters.time(
        DateTime.fromMillisecondsSinceEpoch(group.validUntil),
      ),
    );
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: label,
          footer: CatchText(
            leaves || destination == null ? until : '$destination\n$until',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            if (leaves)
              CatchLinkRow(
                title: l10n.eventAssistanceDepartureTitle,
                support: destination,
                onTap: () => showCatchBottomSheet<void>(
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
              CatchLinkRow(
                title: l10n.eventAssistanceCheckpointTitle,
                onTap: () => showCatchBottomSheet<void>(
                  context: context,
                  builder: (_) => EventAssistanceCheckpointSheet(
                    scope: checkpoint.scope,
                    groupLabel: label,
                  ),
                ),
              ),
          ],
        ),
        EventAssistancePeopleSection(
          title: sweeps
              ? l10n.eventSuccessAccountabilityTitle
              : group.guests.isEmpty
              ? null
              : l10n.staffGroupsGuests(count: group.guests.length),
          note: sweeps
              ? l10n.eventSuccessAccountabilityProgress(
                  resolved: visited
                      .where(
                        (guest) =>
                            guest.visit!.disposition !=
                            AssistanceVisitDisposition.unresolved,
                      )
                      .length,
                  total: visited.length,
                )
              : null,
          empty: l10n.staffGroupsGuests(count: 0),
          people: [
            for (final guest in sweeps ? visited : group.guests)
              (
                name: guest.displayName,
                row: CatchPersonRow(
                  key: ValueKey('duty.guest.${guest.attendeeId}'),
                  name: guest.displayName,
                  support: switch (guest.visit) {
                    final visit? => assistanceVisitLabel(
                      l10n,
                      visit.disposition,
                    ),
                    null => null,
                  },
                  onTap:
                      guest.visit != null &&
                          group.allows(
                            AssistanceGroupPermission.resolveAccountability,
                          )
                      ? () => _review(context, guest.attendeeId)
                      : null,
                ),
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
