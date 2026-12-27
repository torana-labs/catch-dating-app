import 'package:catch_host_app/programs/planner/program_team_body.dart';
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
    return CatchSheet.standard(
      title: invite.name,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-invite-share'),
        label: l10n.hostProgramTeamInviteShare,
        role: CatchButtonEmphasis.commit,
        onPressed: () =>
            Navigator.of(context).pop(HostProgramPendingInviteAction.share),
      ),
      child: CatchStack(
        align: CatchStackAlign.start,
        gap: CatchStackGap.g24,
        children: [
          CatchStack(
            align: CatchStackAlign.start,
            gap: CatchStackGap.g4,
            children: [
              CatchText(
                [for (final duty in invite.duties) programDutyLabel(l10n, duty)]
                    .join(' · '),
                variant: CatchTextVariant.labelAction,
              ),
              CatchText(
                l10n.hostProgramTeamInvitePending(number: invite.phone),
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          CatchButton(
            key: const ValueKey<String>('host-programme-invite-cancel'),
            label: l10n.hostProgramTeamInviteCancel,
            variant: CatchButtonVariant.danger,
            onPressed: () => Navigator.of(
              context,
            ).pop(HostProgramPendingInviteAction.cancel),
          ),
        ],
      ),
    );
  }
}
