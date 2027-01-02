import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_kernel/phone_display.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the planner chose for someone who hasn't joined yet.
enum HostProgramPendingInviteAction { share, cancel }

/// One pending invite: how the person joins, share it again, or cancel it.
class HostProgramPendingInviteSheet extends StatelessWidget {
  const HostProgramPendingInviteSheet({super.key, required this.invite});

  final ProgramStaffInvite invite;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.hostProgramTeamJob,
              value: [
                for (final duty in invite.duties) programDutyLabel(l10n, duty),
              ].join(', '),
            ),
          ],
        ),
      ],
      title: invite.name,
      subtitle: l10n.hostProgramTeamInvitePending(
        number: phoneForReading(invite.phone),
      ),
      primary: CatchDockAction(
        key: const ValueKey<String>('host-programme-invite-share'),
        label: l10n.hostProgramTeamInviteShare,
        onPressed: () =>
            Navigator.of(context).pop(HostProgramPendingInviteAction.share),
      ),
      secondary: CatchDockAction(
        key: const ValueKey<String>('host-programme-invite-cancel'),
        label: l10n.hostProgramTeamInviteCancel,
        destructive: true,
        onPressed: () =>
            Navigator.of(context).pop(HostProgramPendingInviteAction.cancel),
      ),
    );
  }
}
