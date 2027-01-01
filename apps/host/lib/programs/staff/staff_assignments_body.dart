import 'package:catch_host_app/programs/staff/widgets/staff_invites_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the work list is: reading the grants, showing them, or unable to.
enum StaffAssignmentsStatus { loading, content, error }

/// Every program and event this account works at, grouped by organiser,
/// each with its jobs and when access ends. A program admin also gets the
/// team beside it. Invites waiting for this person come first.
class StaffAssignmentsBody extends StatelessWidget {
  const StaffAssignmentsBody({
    super.key,
    required this.status,
    required this.assignments,
    this.invites = const [],
    this.onJoinInvite,
    required this.onOpen,
    required this.onTeam,
    required this.onRetry,
  });

  final StaffAssignmentsStatus status;
  final List<HostWorkAssignment> assignments;
  final List<ProgramStaffInvite> invites;
  final ValueChanged<ProgramStaffInvite>? onJoinInvite;
  final ValueChanged<HostWorkAssignment> onOpen;
  final ValueChanged<HostWorkAssignment> onTeam;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<List<HostWorkAssignment>>(
      data: switch (status) {
        StaffAssignmentsStatus.loading => const CatchData.loading(),
        StaffAssignmentsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffJobsErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        StaffAssignmentsStatus.content
            when assignments.isEmpty && invites.isEmpty =>
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.event,
              title: l10n.hostStaffWorkEmptyTitle,
              message: l10n.hostStaffWorkEmptyBody,
            ),
          ),
        StaffAssignmentsStatus.content => CatchData.ready(assignments),
      },
      sample: _sample,
      sectionsBuilder: (assignments) => [
        if (invites.isNotEmpty)
          StaffInvitesSection(
            invites: invites,
            onJoin: (invite) => onJoinInvite?.call(invite),
          ),
        for (final group in _byOrganizer(assignments).entries)
          CatchSection(
            title: group.key,
            children: [
              for (final assignment in group.value)
                CatchIndexRow(
                  key: ValueKey<String>('staff-work-${assignment.scopeId}'),
                  icon: assignment.isProgram
                      ? CatchIcons.celebrate
                      : CatchIcons.ticket,
                  title: assignment.title,
                  subtitle: [
                    ?assignment.subtitle,
                    _duties(l10n, assignment),
                  ].where((part) => part.isNotEmpty).join(' · '),
                  meta: switch (assignment.grantExpiresAt) {
                    final endsAt? => l10n.hostStaffWorkEnds(
                      date: AppTimeFormatters.longDate(endsAt.toLocal()),
                    ),
                    null => null,
                  },
                  end: staffAssignmentHasTeam(assignment)
                      ? CatchRowEnd.action(
                          label: l10n.hostStaffWorkTeam,
                          onPressed: () => onTeam(assignment),
                        )
                      : const CatchRowEnd.opens(),
                  onTap: () => onOpen(assignment),
                ),
            ],
          ),
      ],
    );
  }
}

/// A list of the usual shape, drawn grey while the real one loads.
final _sample = [_sampleAssignment(1), _sampleAssignment(2)];

// Each row needs its own id: the page builds its keys from them.
HostWorkAssignment _sampleAssignment(int index) => HostWorkAssignment(
  kind: HostWorkScopeKind.event,
  scopeId: 'loading-$index',
  organizerId: 'loading',
  title: CatchSkeleton.sampleRecordTitle,
  subtitle: CatchSkeleton.sampleMetadataText,
  organizerName: CatchSkeleton.sampleContextText,
  duties: const [],
  grantExpiresAt: null,
);

Map<String, List<HostWorkAssignment>> _byOrganizer(
  List<HostWorkAssignment> assignments,
) {
  final groups = <String, List<HostWorkAssignment>>{};
  for (final assignment in assignments) {
    groups.putIfAbsent(assignment.organizerName, () => []).add(assignment);
  }
  return groups;
}

/// A program admin who also holds other jobs opens the team from the row.
bool staffAssignmentHasTeam(HostWorkAssignment assignment) =>
    assignment.isProgram &&
    assignment.duties.any((duty) => duty.duty == HostWorkDuty.programAdmin) &&
    assignment.duties.any((duty) => duty.duty != HostWorkDuty.programAdmin);

String _duties(AppLocalizations l10n, HostWorkAssignment assignment) =>
    assignment.duties
        .map(
          (duty) => switch (duty.duty) {
            HostWorkDuty.programAdmin ||
            HostWorkDuty.programCoordinator => l10n.hostStaffDutyCoordinator,
            HostWorkDuty.guestRelations => l10n.hostStaffDutyGuests,
            HostWorkDuty.communications => l10n.hostStaffDutyMessages,
            HostWorkDuty.functionCheckIn => l10n.hostStaffDutyDoor,
            HostWorkDuty.functionLead => l10n.hostStaffDutyLead,
            HostWorkDuty.airportGreeter => l10n.hostStaffDutyGreeter,
            HostWorkDuty.hotelDesk => l10n.hostStaffDutyHotel,
            HostWorkDuty.transportDispatcher => l10n.hostStaffDutyDispatch,
            HostWorkDuty.reconciliationViewer => l10n.hostStaffDutyReconcile,
            HostWorkDuty.stakeholderViewer => l10n.hostStaffDutyCounts,
            HostWorkDuty.eventLead => l10n.hostStaffDutyEventLead,
          },
        )
        .toSet()
        .join(' · ');
