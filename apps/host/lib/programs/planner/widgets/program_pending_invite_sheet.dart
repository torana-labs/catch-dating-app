import 'dart:async';

import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_kernel/phone_display.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One pending invite: how the person joins, share it again, or cancel it.
class HostProgramPendingInviteSheet extends StatefulWidget {
  const HostProgramPendingInviteSheet({
    super.key,
    required this.invite,
    required this.onShare,
    required this.onCancel,
  });

  final ProgramStaffInvite invite;

  /// Shares it again, once the sheet has closed.
  final VoidCallback onShare;

  /// Cancels it, and answers null or why it failed.
  final Future<String?> Function() onCancel;

  @override
  State<HostProgramPendingInviteSheet> createState() =>
      _HostProgramPendingInviteSheetState();
}

class _HostProgramPendingInviteSheetState
    extends State<HostProgramPendingInviteSheet>
    with HostProgramSheetSaving {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final invite = widget.invite;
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
      error: saveError,
      primary: CatchDockAction(
        key: const ValueKey<String>('host-programme-invite-share'),
        label: l10n.hostProgramTeamInviteShare,
        onPressed: () {
          Navigator.of(context).pop();
          widget.onShare();
        },
      ),
      secondary: CatchDockAction(
        key: const ValueKey<String>('host-programme-invite-cancel'),
        label: l10n.hostProgramTeamInviteCancel,
        destructive: true,
        loading: saving,
        onPressed: () => unawaited(save(widget.onCancel)),
      ),
    );
  }
}
