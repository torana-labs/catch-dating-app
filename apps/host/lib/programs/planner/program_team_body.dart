import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The groups the team board shows, each a set of duties.
enum HostProgramTeamGroup { running, guests, airport, hotels, doors, family }

HostProgramTeamGroup programTeamGroup(ProgramStaffDuty duty) => switch (duty) {
  ProgramStaffDuty.programAdmin ||
  ProgramStaffDuty.programCoordinator => HostProgramTeamGroup.running,
  ProgramStaffDuty.guestRelations ||
  ProgramStaffDuty.communications => HostProgramTeamGroup.guests,
  ProgramStaffDuty.airportGreeter ||
  ProgramStaffDuty.transportDispatcher => HostProgramTeamGroup.airport,
  ProgramStaffDuty.hotelDesk => HostProgramTeamGroup.hotels,
  ProgramStaffDuty.functionCheckIn ||
  ProgramStaffDuty.functionLead => HostProgramTeamGroup.doors,
  ProgramStaffDuty.reconciliationViewer ||
  ProgramStaffDuty.stakeholderViewer => HostProgramTeamGroup.family,
};

String programDutyLabel(AppLocalizations l10n, ProgramStaffDuty duty) =>
    switch (duty) {
      ProgramStaffDuty.programAdmin => l10n.hostProgramDutyAdmin,
      ProgramStaffDuty.programCoordinator => l10n.hostProgramDutyCoordinator,
      ProgramStaffDuty.guestRelations => l10n.hostProgramDutyGuestRelations,
      ProgramStaffDuty.communications => l10n.hostProgramDutyCommunications,
      ProgramStaffDuty.functionCheckIn => l10n.hostProgramDutyDoor,
      ProgramStaffDuty.functionLead => l10n.hostProgramDutyLead,
      ProgramStaffDuty.airportGreeter => l10n.hostProgramDutyGreeter,
      ProgramStaffDuty.hotelDesk => l10n.hostProgramDutyHotelDesk,
      ProgramStaffDuty.transportDispatcher => l10n.hostProgramDutyDispatcher,
      ProgramStaffDuty.reconciliationViewer =>
        l10n.hostProgramDutyReconciliation,
      ProgramStaffDuty.stakeholderViewer => l10n.hostProgramDutyFamily,
    };

/// The team in board order: the views, three numbers, the access notice
/// and a section per group of people with their state.
class HostProgramTeamBody extends StatelessWidget {
  const HostProgramTeamBody({
    super.key,
    required this.state,
    required this.onRemove,
    required this.onRetry,
  });

  final HostProgramReport<ProgramStaffList> state;

  /// Null when nobody can be removed (an archived program).
  final ValueChanged<ProgramStaffMember>? onRemove;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final staff = state.value;
    if (state.status != HostProgramStatus.ready || staff == null) {
      return HostProgramStateBody(status: state.status, onRetry: onRetry);
    }
    final members = staff.members;
    final active = members
        .where((m) => m.status == ProgramStaffStatus.active)
        .length;
    final waiting = members
        .where((m) => m.status == ProgramStaffStatus.approvalRequired)
        .length;
    final byGroup = <HostProgramTeamGroup, List<ProgramStaffMember>>{};
    for (final member in members) {
      final first = member.duties.firstOrNull;
      final group = first == null
          ? HostProgramTeamGroup.running
          : programTeamGroup(first.duty);
      byGroup.putIfAbsent(group, () => []).add(member);
    }
    return CatchPageBody.screen(
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostProgramTeamPeople,
              value: '${members.length}',
              mode: CatchMetricTileMode.plain,
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTeamJoined,
              value: '$active',
              mode: CatchMetricTileMode.plain,
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTeamWaiting,
              value: '$waiting',
              mode: CatchMetricTileMode.plain,
            ),
          ],
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.protected,
          body: l10n.hostProgramTeamNotice,
        ),
        if (members.isEmpty)
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.hostProgramTeamEmpty,
          ),
        for (final group in HostProgramTeamGroup.values)
          if (byGroup[group] case final people?)
            CatchSection(
              key: ValueKey<String>('host-programme-team-${group.name}'),
              title: switch (group) {
                HostProgramTeamGroup.running => l10n.hostProgramTeamRunning,
                HostProgramTeamGroup.guests => l10n.hostProgramTeamGuests,
                HostProgramTeamGroup.airport => l10n.hostProgramTeamAirport,
                HostProgramTeamGroup.hotels => l10n.hostProgramTeamHotels,
                HostProgramTeamGroup.doors => l10n.hostProgramTeamDoors,
                HostProgramTeamGroup.family => l10n.hostProgramTeamFamily,
              },
              children: [
                for (final member in people)
                  CatchIndexRow(
                    key: ValueKey<String>('host-programme-staff-${member.uid}'),
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: member.displayName,
                    ),
                    title: member.displayName,
                    subtitle: [
                      for (final duty in member.duties)
                        programDutyLabel(l10n, duty.duty),
                    ].join(' · '),
                    badge: switch (member.status) {
                      ProgramStaffStatus.active => CatchIndexRowBadge(
                        label: l10n.hostProgramTeamJoinedBadge,
                        tone: CatchBadgeTone.success,
                      ),
                      ProgramStaffStatus.approvalRequired => CatchIndexRowBadge(
                        label: l10n.hostProgramTeamInvitedBadge,
                        tone: CatchBadgeTone.warning,
                      ),
                      ProgramStaffStatus.expired => CatchIndexRowBadge(
                        label: l10n.hostProgramTeamExpiredBadge,
                      ),
                      ProgramStaffStatus.revoked => CatchIndexRowBadge(
                        label: l10n.hostProgramTeamRemovedBadge,
                      ),
                    },
                    action:
                        onRemove == null ||
                            member.status == ProgramStaffStatus.revoked
                        ? null
                        : CatchIndexRowAction(
                            label: l10n.hostProgramTeamRemove,
                            onPressed: () => onRemove!(member),
                          ),
                    onTap: null,
                  ),
              ],
            ),
      ],
    );
  }
}
