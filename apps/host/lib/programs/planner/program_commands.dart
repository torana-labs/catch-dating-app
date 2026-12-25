import 'dart:async';

import 'package:catch_host_app/people/pending_copy.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_host_app/programs/programs/presentation/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/domain/program_models.dart';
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

/// Says a staff invite was sent and offers to cancel it. The invite stops
/// working once canceled; one accepted or canceled meanwhile stays as it is,
/// and the notice says so. After a failure the offer comes back.
void showHostProgramInvited(
  BuildContext context, {
  required String programId,
  required String inviteId,
  required String name,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  final offer = 'programme.invite.$inviteId';
  var canceling = false;
  Future<void> cancel() async {
    if (canceling || !context.mounted) return;
    canceling = true;
    // Notices wait their turn: the offer goes so what happened shows now.
    container
        .read(catchNoticeControllerProvider.notifier)
        .dismissByDedupeKey(offer);
    var changed = true;
    final ok = await runHostProgramCommand(
      context,
      programId: programId,
      reason: 'cancel a programme staff invite',
      run: (controller) async {
        final result = await controller.cancelStaffInvite(
          programId: programId,
          inviteId: inviteId,
        );
        changed = !result.alreadyApplied;
        return result;
      },
    );
    if (!context.mounted) return;
    if (!ok) {
      showHostProgramInvited(
        context,
        programId: programId,
        inviteId: inviteId,
        name: name,
      );
      return;
    }
    showCatchNotice(
      context,
      changed
          ? PendingHostCopy.hostProgramTeamInviteCanceled(name: name)
          : PendingHostCopy.hostProgramTeamInviteUsed(name: name),
    );
  }

  showCatchNotice(
    context,
    context.l10n.hostProgramTeamInvited(name: name),
    dedupeKey: offer,
    actionLabel: PendingHostCopy.hostProgramTeamInviteCancel,
    onAction: () => unawaited(cancel()),
  );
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
