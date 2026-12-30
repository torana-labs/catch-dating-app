import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/programmes.dart';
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
    required this.onInvite,
    required this.onRetry,
    this.onInviteSomeone,
  });

  final HostProgramReport<HostProgramTeam> state;

  /// Null when nobody can be removed (an archived program).
  final ValueChanged<ProgramStaffMember>? onRemove;

  /// Opens a pending invite; null on an archived program.
  final ValueChanged<ProgramStaffInvite>? onInvite;

  /// Invites somebody new; null on an archived program.
  final VoidCallback? onInviteSomeone;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final team = state.value;
    if (state.status != HostProgramStatus.ready || team == null) {
      return HostProgramStateBody(
        status: state.status,
        title: l10n.loadFailedYourTeam,
        error: state.error ?? state.program.error,
        onRetry: onRetry,
      );
    }
    final members = team.staff.members;
    final invites = team.invites ?? const <ProgramStaffInvite>[];
    if (members.isEmpty && (team.invites?.isEmpty ?? false)) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(switch (onInviteSomeone) {
          final invite? => CatchEmptyReason.firstUse(
            title: l10n.emptyTeamTitle,
            message: l10n.emptyTeamBody2,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-programme-team-first'),
              label: l10n.hostProgramTeamInvite,
              onPressed: invite,
            ),
          ),
          null => CatchEmptyReason.fillsItself(title: l10n.emptyTeamTitle),
        }, icon: CatchIcons.people),
      );
    }
    // Counts that include the invites are unknown when those can't be read.
    String withInvites(int count) =>
        team.invites == null ? '—' : '${count + invites.length}';
    final active = members
        .where((m) => m.status == ProgramStaffStatus.active)
        .length;
    final waiting = members
        .where((m) => m.status == ProgramStaffStatus.approvalRequired)
        .length;
    HostProgramTeamGroup groupOf(Iterable<ProgramStaffDuty> duties) =>
        duties.isEmpty
        ? HostProgramTeamGroup.running
        : programTeamGroup(duties.first);
    final byGroup = <HostProgramTeamGroup, List<ProgramStaffMember>>{};
    for (final member in members) {
      byGroup
          .putIfAbsent(groupOf(member.duties.map((d) => d.duty)), () => [])
          .add(member);
    }
    final invitesByGroup = <HostProgramTeamGroup, List<ProgramStaffInvite>>{};
    for (final invite in invites) {
      invitesByGroup.putIfAbsent(groupOf(invite.duties), () => []).add(invite);
    }
    return CatchPageBody.screen(
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          minShare: 96,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostProgramTeamPeople,
              value: withInvites(members.length),
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTeamJoined,
              value: '$active',
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramTeamWaiting,
              value: withInvites(waiting),
            ),
          ],
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.protected,
          body: l10n.hostProgramTeamNotice,
        ),
        if (team.invites == null)
          CatchSection.failed(
            key: const ValueKey<String>('host-programme-team-invites-failed'),
            message: l10n.hostStaffInvitesFailed,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          ),
        for (final group in HostProgramTeamGroup.values)
          if (CatchFilled.of([
                for (final member
                    in byGroup[group] ?? const <ProgramStaffMember>[])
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
                    end:
                        onRemove == null ||
                            member.status == ProgramStaffStatus.revoked
                        ? const CatchRowEnd.none()
                        : CatchRowEnd.action(
                            label: l10n.hostProgramTeamRemove,
                            onPressed: () => onRemove!(member),
                          ),
                    onTap: null,
                  ),
                for (final invite
                    in invitesByGroup[group] ?? const <ProgramStaffInvite>[])
                  CatchIndexRow(
                    key: ValueKey<String>('host-programme-invite-${invite.id}'),
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: invite.name,
                    ),
                    title: invite.name,
                    subtitle: [
                      for (final duty in invite.duties)
                        programDutyLabel(l10n, duty),
                    ].join(' · '),
                    badge: CatchIndexRowBadge(
                      label: l10n.hostProgramTeamInvitedBadge,
                      tone: CatchBadgeTone.warning,
                    ),
                    end: onInvite == null
                        ? const CatchRowEnd.none()
                        : const CatchRowEnd.opens(),
                    onTap: onInvite == null ? null : () => onInvite!(invite),
                  ),
              ])
              case final rows?)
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
              children: [...rows],
            ),
      ],
    );
  }
}
