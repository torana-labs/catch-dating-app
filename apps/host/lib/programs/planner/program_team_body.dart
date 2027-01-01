import 'package:catch_host_app/programs/planner/program_reports_state.dart';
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

/// The team in board order: the access notice, then a section per group of
/// people, each opening who it is.
class HostProgramTeamBody extends StatelessWidget {
  const HostProgramTeamBody({
    super.key,
    required this.state,
    required this.onMember,
    required this.onInvite,
    required this.onRetry,
    this.failed,
  });

  final HostProgramReport<HostProgramTeam> state;

  /// Opens someone on the team; null on an archived program.
  final ValueChanged<ProgramStaffMember>? onMember;

  /// Opens a pending invite; null on an archived program.
  final ValueChanged<ProgramStaffInvite>? onInvite;

  /// The phone number of the invite whose sharing or canceling failed, and why.
  final ({String phone, String why})? failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostProgramTeam>(
      data: hostProgramData(
        l10n,
        status: state.status,
        value: state.value,
        onRetry: onRetry,
      ),
      sample: hostProgramTeamSample,
      sectionsBuilder: (team) {
        final members = team.staff.members;
        final invites = team.invites ?? const <ProgramStaffInvite>[];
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
        final invitesByGroup =
            <HostProgramTeamGroup, List<ProgramStaffInvite>>{};
        for (final invite in invites) {
          invitesByGroup
              .putIfAbsent(groupOf(invite.duties), () => [])
              .add(invite);
        }
        return [
          CatchNotice.inline(
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.protected,
            body: l10n.hostProgramTeamNotice,
          ),
          if (team.invites == null)
            CatchNotice.inline(
              key: const ValueKey<String>('host-programme-team-invites-failed'),
              tone: CatchNoticeTone.warning,
              icon: CatchIcons.info,
              body: l10n.hostStaffInvitesFailed,
              actions: [
                CatchNoticeAction.reload(
                  label: l10n.hostStaffTryAgain,
                  onPressed: onRetry,
                ),
              ],
            ),
          if (members.isEmpty && (team.invites?.isEmpty ?? false))
            CatchEmptyState(
              icon: CatchIcons.people,
              title: l10n.hostProgramTeamEmpty,
            ),
          for (final group in HostProgramTeamGroup.values)
            if (byGroup.containsKey(group) || invitesByGroup.containsKey(group))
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
                  for (final member
                      in byGroup[group] ?? const <ProgramStaffMember>[])
                    CatchPersonRow(
                      key: ValueKey<String>(
                        'host-programme-staff-${member.uid}',
                      ),
                      name: member.displayName,
                      support: [
                        for (final duty in member.duties)
                          programDutyLabel(l10n, duty.duty),
                      ].join(' · '),
                      // Only someone who can't work yet, or any more, is marked.
                      badge: switch (member.status) {
                        ProgramStaffStatus.active => null,
                        ProgramStaffStatus.approvalRequired =>
                          CatchIndexRowBadge(
                            label: l10n.hostProgramTeamInvitedBadge,
                            emphasis: CatchBadgeEmphasis.outline,
                          ),
                        ProgramStaffStatus.expired => CatchIndexRowBadge(
                          label: l10n.hostProgramTeamExpiredBadge,
                        ),
                        ProgramStaffStatus.revoked => CatchIndexRowBadge(
                          label: l10n.hostProgramTeamRemovedBadge,
                        ),
                      },
                      onTap: switch (onMember) {
                        final open?
                            when member.status != ProgramStaffStatus.revoked =>
                          () => open(member),
                        _ => null,
                      },
                    ),
                  for (final invite
                      in invitesByGroup[group] ??
                          const <ProgramStaffInvite>[]) ...[
                    if (failed case final failed?
                        when failed.phone == invite.phone)
                      CatchNotice.inline(
                        tone: CatchNoticeTone.danger,
                        body: failed.why,
                      ),
                    CatchPersonRow(
                      key: ValueKey<String>(
                        'host-programme-invite-${invite.id}',
                      ),
                      name: invite.name,
                      support: [
                        for (final duty in invite.duties)
                          programDutyLabel(l10n, duty),
                      ].join(' · '),
                      badge: CatchIndexRowBadge(
                        label: l10n.hostProgramTeamInvitedBadge,
                        emphasis: CatchBadgeEmphasis.outline,
                      ),
                      onTap: onInvite == null ? null : () => onInvite!(invite),
                    ),
                  ],
                ],
              ),
        ];
      },
    );
  }
}

/// The shape of the page while it loads, never shown as text.
final HostProgramTeam hostProgramTeamSample = (
  staff: ProgramStaffList(
    programId: '',
    members: [
      for (var index = 0; index < 4; index++)
        ProgramStaffMember(
          uid: 'loading-$index',
          displayName: CatchSkeleton.samplePersonName,
          phoneLastFour: '',
          duties: const [],
          status: ProgramStaffStatus.active,
          expiresAt: DateTime(2026),
          revision: 0,
        ),
    ],
  ),
  invites: const [],
);
