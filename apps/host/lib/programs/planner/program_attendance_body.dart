import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_attendance_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Attendance: how many came and how many said they would, each function with
/// who came, and Wrapping up. A number that is still zero is left out.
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
    return CatchDataBody<ProgramAttendanceReport>(
      data: switch (state.status) {
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready when report != null => CatchData.ready(report),
        _ => const CatchData.loading(),
      },
      sample: hostProgramAttendanceSample,
      sectionsBuilder: (report) => [
        if (report.functions.isEmpty)
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.hostProgramAttendanceEmptyTitle,
            message: l10n.hostProgramAttendanceEmptyBody,
          )
        else ...[
          if (report.programCheckedInGuests > 0)
            CatchMetricSection(
              children: [
                CatchMetricTile.stat(
                  label: l10n.hostProgramAttendanceCheckIns,
                  value: '${report.programCheckedInGuests}',
                ),
                CatchMetricTile.stat(
                  label: l10n.hostProgramAttendanceCame,
                  value: '${report.programAttendingGuests}',
                ),
              ],
            ),
          CatchSection(
            title: l10n.hostProgramAttendanceByFunction,
            note: report.programCheckedInGuests == 0
                ? l10n.hostProgramAttendanceNobody
                : null,
            children: [
              for (final function in report.functions)
                ProgramFunctionAttendanceRow(
                  key: ValueKey<String>(
                    'host-programme-attendance-${function.functionId}',
                  ),
                  name: state.functionName(function.functionId),
                  attendance: function,
                ),
            ],
          ),
        ],
        CatchSection(
          title: l10n.hostProgramAttendanceWrapUp,
          footer: CatchText(
            l10n.hostProgramAttendanceArchiveBody,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
          children: [
            if (report.functions.isNotEmpty)
              CatchIndexRow(
                key: const ValueKey<String>('host-programme-attendance-export'),
                icon: CatchIcons.download,
                title: l10n.hostProgramAttendanceExport,
                titleMaxLines: 2,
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
              titleMaxLines: 2,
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
