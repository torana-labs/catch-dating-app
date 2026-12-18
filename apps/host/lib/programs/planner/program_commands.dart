import 'dart:async';

import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_host_app/programs/programs/presentation/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Runs one planner command, refreshes the program on success and shows
/// the error as a notice on failure. Returns whether it succeeded.
Future<bool> runHostProgramCommand(
  BuildContext context, {
  required String programId,
  required String reason,
  required Future<Object?> Function(ProgramWorkspaceController controller) run,
  String? done,
}) async {
  // Captured before the write: the screen may be gone when it finishes. The
  // write and the refresh run through the screen's container.
  final container = ProviderScope.containerOf(context, listen: false);
  final logger = container.read(errorLoggerProvider);
  try {
    await run(container.read(programWorkspaceControllerProvider.notifier));
  } on Object catch (error, stackTrace) {
    logger.logError(error, stackTrace, reason: reason);
    if (context.mounted) {
      showCatchNoticeError(context, error, errorContext: AppErrorContext.event);
    }
    return false;
  }
  refreshHostProgramIn(container, programId);
  if (done != null && context.mounted) showCatchNotice(context, done);
  return true;
}

/// Opens the function sheet and saves what it returns through
/// `upsertProgramFunction`, fenced by the function revision.
Future<void> editHostProgramFunction(
  BuildContext context, {
  required OrganizerProgramSettings program,
  OrganizerFunctionDetail? function,
}) async {
  final draft = await showCatchBottomSheet<HostProgramFunctionDraft>(
    context: context,
    builder: (_) =>
        HostProgramFunctionSheet(program: program, function: function),
  );
  if (draft == null || !context.mounted) return;
  unawaited(
    runHostProgramCommand(
      context,
      programId: program.programId,
      reason: 'save a programme function',
      done: context.l10n.hostProgramFunctionSaved,
      run: (controller) => controller.upsertFunction(
        programId: program.programId,
        functionId: function?.functionId,
        expectedRevision: function?.revision,
        name: draft.name,
        venueName: draft.venue,
        startsAt: draft.startsAt,
        endsAt: draft.endsAt,
      ),
    ),
  );
}
