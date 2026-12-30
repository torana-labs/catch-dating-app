import 'package:catch_host_app/programs/staff/widgets/staff_invites_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Every program and event this account works at, grouped by organiser,
/// each with its jobs and when access ends. A program admin also gets the
/// team beside it. Invites waiting for this person come first.
///
/// The work and the invites are two reads. What one of them brought shows
/// while the other is out or has failed, and there is no work only once both
/// have said so.
class StaffAssignmentsBody extends StatelessWidget {
  const StaffAssignmentsBody({
    super.key,
    required this.work,
    required this.invites,
    this.onJoinInvite,
    required this.onOpen,
    required this.onTeam,
    required this.onRetry,
  });

  final CatchAsyncState<List<HostWorkAssignment>> work;
  final CatchAsyncState<List<ProgramStaffInvite>> invites;
  final ValueChanged<ProgramStaffInvite>? onJoinInvite;
  final ValueChanged<HostWorkAssignment> onOpen;
  final ValueChanged<HostWorkAssignment> onTeam;

  /// Reads again whichever of the two failed.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final assignments = work.value ?? const <HostWorkAssignment>[];
    final waiting = invites.value ?? const <ProgramStaffInvite>[];
    if (assignments.isEmpty && waiting.isEmpty) {
      final error = work.error ?? (work.hasData ? invites.error : null);
      return CatchPageBody.screen(
        child: switch (error) {
          final error? => CatchLocalizedErrorState(
            error,
            title: l10n.loadFailedYourWork,
            onRetry: onRetry,
          ),
          null when !work.hasData || !invites.hasData =>
            const CatchSkeleton.page(CatchSkeletonBlock.rows),
          null => CatchEmptyState.because(
            CatchEmptyReason.fillsItself(
              title: l10n.hostStaffWorkEmptyTitle,
              message: l10n.emptyWorkBody,
            ),
            icon: CatchIcons.checklist,
          ),
        },
      );
    }
    final groups = <String, List<HostWorkAssignment>>{};
    for (final assignment in assignments) {
      groups.putIfAbsent(assignment.organizerName, () => []).add(assignment);
    }
    return CatchPageBody.screen(
      children: [
        if (waiting.isNotEmpty)
          StaffInvitesSection(
            invites: waiting,
            onJoin: (invite) => onJoinInvite?.call(invite),
          ),
        for (final group in groups.entries)
          if (CatchFilled.of(group.value) case final jobs?)
            CatchSection(
              title: group.key,
              children: [
                for (final assignment in jobs)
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
        if (!work.hasData)
          work.error == null
              ? const CatchSection.loading()
              : CatchSection.failed(
                  message: l10n.loadFailedYourWork,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetry,
                ),
        if (!invites.hasData && invites.error != null)
          CatchSection.failed(
            key: const ValueKey<String>('staff-invites-failed'),
            title: l10n.hostStaffInvitesTitle,
            message: l10n.hostStaffInvitesFailed,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          ),
      ],
    );
  }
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
