import 'dart:async';

import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One person on the team: their jobs, until when they can work, and Remove.
class HostProgramStaffMemberSheet extends StatefulWidget {
  const HostProgramStaffMemberSheet({
    super.key,
    required this.member,
    required this.onRemove,
  });

  final ProgramStaffMember member;

  /// Ends their access, and answers null or why it failed.
  final Future<String?> Function() onRemove;

  @override
  State<HostProgramStaffMemberSheet> createState() =>
      _HostProgramStaffMemberSheetState();
}

class _HostProgramStaffMemberSheetState
    extends State<HostProgramStaffMemberSheet>
    with HostProgramSheetSaving {
  Future<void> _remove() async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.hostProgramTeamRemoveTitle(name: widget.member.displayName),
      message: l10n.hostProgramTeamRemoveBody,
      confirmLabel: l10n.hostProgramTeamRemove,
      danger: true,
    );
    if (confirmed == true && mounted) unawaited(save(widget.onRemove));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final member = widget.member;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            if (member.duties.isNotEmpty)
              CatchFactRow(
                label: l10n.hostProgramTeamJob,
                value: [
                  for (final duty in member.duties)
                    programDutyLabel(l10n, duty.duty),
                ].join(', '),
              ),
            CatchFactRow(
              label: l10n.hostProgramTeamAccessUntil,
              value: AppTimeFormatters.weekdayDayMonth(member.expiresAt),
            ),
          ],
        ),
      ],
      key: const ValueKey<String>('host-programme-staff-sheet'),
      title: member.displayName,
      subtitle: member.status == ProgramStaffStatus.expired
          ? l10n.hostProgramTeamExpiredBadge
          : null,
      error: saveError,
      secondary: CatchDockAction(
        key: const ValueKey<String>('host-programme-staff-remove'),
        label: l10n.hostProgramTeamRemovePerson(name: member.displayName),
        destructive: true,
        loading: saving,
        onPressed: () => unawaited(_remove()),
      ),
    );
  }
}
