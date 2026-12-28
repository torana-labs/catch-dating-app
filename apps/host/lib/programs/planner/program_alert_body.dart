import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A staff alert: what sets it off, who on the team gets it, what it says
/// and how loudly it shows. Only the level can change.
class HostProgramAlertBody extends StatelessWidget {
  const HostProgramAlertBody({
    super.key,
    required this.alert,
    required this.nobodyGetsIt,
    required this.onLevel,
    this.error,
  });

  final ProgramStaffAlert alert;

  /// Nobody on the team has the job this goes to. False until the team is
  /// read.
  final bool nobodyGetsIt;
  final ValueChanged<ProgramAlertLevel> onLevel;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final duty = alert.staffDuty;
    return CatchPageBody.screen(
      children: [
        if (error case final error?)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: error,
          ),
        if (nobodyGetsIt && duty != null)
          CatchNotice.inline(
            key: const ValueKey<String>('host-programme-alert-nobody'),
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.error,
            body: l10n.hostProgramAlertNobody(
              duty: programDutyLabel(l10n, duty),
            ),
          ),
        CatchSection(
          title: l10n.hostProgramMessageWhat,
          note: l10n.hostProgramAlertBody,
          children: [
            CatchIndexRow(
              title: alert.title,
              subtitle: switch (alert.trigger) {
                final trigger? => hostProgramAlertWhen(l10n, trigger),
                null => null,
              },
              meta: hostProgramAlertAudience(l10n, alert),
              end: const CatchRowEnd.none(),
              onTap: null,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramAlertLevel,
          dividers: CatchSectionPlacement.spaced,
          children: [
            for (final level in ProgramAlertLevel.values)
              CatchChoiceTile(
                key: ValueKey<String>(
                  'host-programme-alert-level-${level.name}',
                ),
                variant: CatchChoiceTileVariant.row,
                contractExemption: 'Staff alert level.',
                title: switch (level) {
                  ProgramAlertLevel.info => l10n.hostMomentSeverityInfo,
                  ProgramAlertLevel.warning => l10n.hostMomentSeverityWarning,
                  ProgramAlertLevel.urgent => l10n.hostMomentSeverityUrgent,
                },
                selected: alert.level == level,
                onTap: () => onLevel(level),
              ),
          ],
        ),
      ],
    );
  }
}
