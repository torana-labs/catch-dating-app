import 'dart:async';

import 'package:catch_host_app/programs/planner/program_attendance_body.dart';
import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/program_attendance_actions_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Attendance (RbProgAttendance): replies against the door, per function.
///
/// Export shares the reconciliation CSV through the kept attendance action
/// controller; Close and archive runs `archiveProgram`, fenced by the
/// program revision.
class HostProgramAttendanceScreen extends ConsumerStatefulWidget {
  const HostProgramAttendanceScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramAttendanceScreen> createState() =>
      _HostProgramAttendanceScreenState();
}

class _HostProgramAttendanceScreenState
    extends ConsumerState<HostProgramAttendanceScreen> {
  bool _exporting = false;
  bool _archiving = false;
  String? _exportFailure;
  String? _archiveFailure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(
      hostProgramAttendanceControllerProvider(widget.programId),
    );
    final program = state.program.program;
    return CatchRoot(
      format: programFormat(program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-attendance-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program?.title,
          title: l10n.hostProgramAttendanceTopBar,
        ),
        body: HostProgramAttendanceBody(
          state: state,
          exporting: _exporting,
          archiving: _archiving,
          exportFailure: _exportFailure,
          archiveFailure: _archiveFailure,
          onExport: () => unawaited(_export(state.program.program?.title)),
          onArchive: program == null || program.status == ProgramStatus.archived
              ? null
              : () => unawaited(_archive(program.revision)),
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramAttendanceReads(widget.programId)),
        ),
      ),
    );
  }

  Future<void> _export(String? title) async {
    final l10n = context.l10n;
    final state = ref.read(
      hostProgramAttendanceControllerProvider(widget.programId),
    );
    final logger = ref.read(errorLoggerProvider);
    setState(() {
      _exporting = true;
      _exportFailure = null;
    });
    try {
      await ref
          .read(programAttendanceActionsProvider.notifier)
          .exportReport(
            programId: widget.programId,
            programTitle: title ?? widget.programId,
            subject: l10n.hostProgramAttendanceExportSubject(
              program: title ?? '',
            ),
            functionNames: {
              for (final function in state.program.functions)
                function.functionId: function.name,
            },
          );
    } on Object catch (error, stackTrace) {
      logger.logError(error, stackTrace, reason: 'export programme attendance');
      if (mounted) {
        setState(
          () => _exportFailure = appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _archive(int revision) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      copy: catchDialogCopy(l10n),
      title: l10n.hostProgramAttendanceArchive,
      message: l10n.hostProgramAttendanceArchiveBody,
      confirmLabel: l10n.hostProgramAttendanceArchiveAction,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _archiving = true);
    await runHostProgramCommand(
      context,
      programId: widget.programId,
      reason: 'archive a programme',
      done: l10n.hostProgramAttendanceArchived,
      onFailed: (message) {
        if (mounted) setState(() => _archiveFailure = message);
      },
      run: (controller) => controller.archiveProgram(
        programId: widget.programId,
        expectedRevision: revision,
      ),
    );
    if (mounted) setState(() => _archiving = false);
  }
}
