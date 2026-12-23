import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Attendance in board order: who came to what, three numbers, each
/// function as a bar of check-ins against replies, and Wrapping up.
class HostProgramAttendanceBody extends StatelessWidget {
  const HostProgramAttendanceBody({
    super.key,
    required this.state,
    required this.onExport,
    required this.onArchive,
    required this.onRetry,
    this.exporting = false,
    this.archiving = false,
  });

  final HostProgramReport<ProgramAttendanceReport> state;
  final VoidCallback onExport;

  /// Null when the program cannot be archived (already archived).
  final VoidCallback? onArchive;
  final VoidCallback onRetry;
  final bool exporting;
  final bool archiving;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report = state.value;
    if (state.status != HostProgramStatus.ready || report == null) {
      return HostProgramStateBody(status: state.status, onRetry: onRetry);
    }
    final checkIns = report.functions.fold(
      0,
      (sum, f) => sum + f.checkedInHeads,
    );
    final walkIns = report.functions.fold(0, (sum, f) => sum + f.walkInHeads);
    final cameShare = report.programAttendingGuests == 0
        ? 0
        : (report.programCheckedInGuests * 100 / report.programAttendingGuests)
              .round();
    return CatchPageBody.screen(
      children: [
        CatchText(
          l10n.hostProgramAttendanceTitle,
          variant: CatchTextVariant.pageTitle,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostProgramAttendanceCheckIns,
              value: '$checkIns',
              mode: CatchMetricTileMode.plain,
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramAttendanceCame,
              value: l10n.hostProgramPercent(value: cameShare),
              mode: CatchMetricTileMode.plain,
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramAttendanceWalkIns,
              value: '$walkIns',
              mode: CatchMetricTileMode.plain,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramAttendanceByFunction,
          empty: l10n.hostProgramScheduleEmpty,
          children: [
            for (final function in report.functions)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-attendance-${function.functionId}',
                ),
                title: state.functionName(function.functionId),
                subtitle: l10n.hostProgramAttendanceLine(
                  came: function.checkedInGuests,
                  coming: function.attendingGuests,
                  missed: function.noShowGuests,
                ),
                end: CatchRowEnd.value(
                  l10n.hostProgramPercent(
                    value: function.attendingGuests == 0
                        ? 0
                        : (function.checkedInGuests *
                                  100 /
                                  function.attendingGuests)
                              .round(),
                  ),
                ),
                progress: function.attendingGuests == 0
                    ? null
                    : CatchIndexRowProgress(
                        value: function.checkedInGuests,
                        max: function.attendingGuests,
                        label: state.functionName(function.functionId),
                      ),
                onTap: null,
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramAttendanceWrapUp,
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-attendance-export'),
              icon: CatchIcons.download,
              title: l10n.hostProgramAttendanceExport,
              subtitle: l10n.hostProgramAttendanceExportBody,
              end: CatchRowEnd.action(
                label: l10n.hostProgramAttendanceExportAction,
                onPressed: exporting ? null : onExport,
              ),
              onTap: null,
            ),
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-attendance-archive'),
              icon: CatchIcons.archive,
              title: l10n.hostProgramAttendanceArchive,
              subtitle: l10n.hostProgramAttendanceArchiveBody,
              end: CatchRowEnd.action(
                label: l10n.hostProgramAttendanceArchiveAction,
                onPressed: archiving ? null : onArchive,
              ),
              onTap: null,
            ),
          ],
        ),
      ],
    );
  }
}
