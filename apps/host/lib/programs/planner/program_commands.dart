import 'dart:async';

import 'package:catch_host_app/events/location_picker_screen.dart'
    show LocationPickerResult, LocationPickerScreen;
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_starter_schedule_sheet.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  // Held until [run] ends: with nobody listening the controller goes after its
  // first write, and a command that saves several things fails on the second.
  final held = container.listen(programWorkspaceControllerProvider, (_, _) {});
  try {
    await run(container.read(programWorkspaceControllerProvider.notifier));
  } on Object catch (error, stackTrace) {
    logger.logError(error, stackTrace, reason: reason);
    if (context.mounted) {
      showCatchNoticeError(context, error, errorContext: AppErrorContext.event);
    }
    return false;
  } finally {
    held.close();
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
          ? context.l10n.hostProgramTeamInviteCanceled(name: name)
          : context.l10n.hostProgramTeamInviteUsed(name: name),
    );
  }

  showCatchNotice(
    context,
    context.l10n.hostProgramTeamInvited(name: name),
    dedupeKey: offer,
    actionLabel: context.l10n.hostProgramTeamInviteCancel,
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
    builder: (sheetContext) => HostProgramFunctionSheet(
      program: program,
      function: function,
      onPickVenue: ({current, label}) =>
          _pickVenue(sheetContext, current: current, label: label),
    ),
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
        details: draft.details,
      ),
    ),
  );
}

/// The map picker over the function sheet, as a venue pin.
Future<ProgramVenuePin?> _pickVenue(
  BuildContext context, {
  ProgramVenuePin? current,
  String? label,
}) async {
  final result = await Navigator.of(context).push<LocationPickerResult>(
    MaterialPageRoute(
      builder: (_) => LocationPickerScreen(
        initialLocation: current == null
            ? null
            : LocationCoordinate(current.latitude, current.longitude),
        initialLabel: label,
      ),
      fullscreenDialog: true,
    ),
  );
  final name = (result?.displayName ?? label ?? '').trim();
  if (result == null || name.isEmpty) return null;
  return ProgramVenuePin(
    name: name,
    address: result.address,
    placeId: result.placeId,
    latitude: result.coordinate.latitude,
    longitude: result.coordinate.longitude,
  );
}

/// Opens the starter schedule and adds the functions it returns, one at a
/// time. Returns whether any were added. When some could not be saved, the
/// saved ones stay and the notice says how many.
Future<bool> addHostProgramStarterSchedule(
  BuildContext context, {
  required OrganizerProgramSettings program,
}) async {
  final drafts = await showCatchBottomSheet<List<HostProgramFunctionDraft>>(
    context: context,
    builder: (_) => HostProgramStarterScheduleSheet(program: program),
  );
  if (drafts == null || drafts.isEmpty || !context.mounted) return false;
  final container = ProviderScope.containerOf(context, listen: false);
  var added = 0;
  final ok = await runHostProgramCommand(
    context,
    programId: program.programId,
    reason: 'add a programme starter schedule',
    done: context.l10n.hostProgramStarterAdded(count: drafts.length),
    run: (controller) async {
      for (final draft in drafts) {
        await controller.upsertFunction(
          programId: program.programId,
          name: draft.name,
          venueName: draft.venue,
          startsAt: draft.startsAt,
          endsAt: draft.endsAt,
          details: draft.details,
        );
        added++;
      }
      return null;
    },
  );
  if (!ok && added > 0) {
    refreshHostProgramIn(container, program.programId);
    if (context.mounted) {
      showCatchNotice(
        context,
        context.l10n.hostProgramStarterPartial(
          count: added,
          total: drafts.length,
        ),
      );
    }
  }
  return added > 0;
}
