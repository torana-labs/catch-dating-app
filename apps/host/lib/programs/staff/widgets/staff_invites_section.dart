import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Invites waiting for the signed-in person, each with Join. The program, the
/// job and who is asking are all they need to decide. With none waiting there
/// is nothing to say.
class StaffInvitesSection extends StatelessWidget {
  const StaffInvitesSection({
    super.key,
    required this.invites,
    required this.onJoin,
  });

  final List<ProgramStaffInvite> invites;
  final ValueChanged<ProgramStaffInvite> onJoin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final invites = CatchFilled.of(this.invites);
    if (invites == null) return const SizedBox.shrink();
    return CatchSection(
      key: const ValueKey<String>('staff-invites'),
      title: l10n.hostStaffInvitesTitle,
      children: [
        for (final invite in invites)
          CatchIndexRow(
            key: ValueKey<String>('staff-invite-${invite.id}'),
            icon: CatchIcons.celebrate,
            title: invite.programTitle ?? l10n.hostStaffInvitesProgram,
            subtitle: [
              for (final duty in invite.duties) programDutyLabel(l10n, duty),
              ?invite.organizerName,
            ].join(' · '),
            end: CatchRowEnd.action(
              label: l10n.hostStaffInvitesJoin,
              onPressed: () => onJoin(invite),
            ),
            onTap: null,
          ),
      ],
    );
  }
}
