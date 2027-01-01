import 'dart:async';

import 'package:catch_host_app/events/location_picker_screen.dart'
    show LocationPickerResult, LocationPickerScreen;
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_pending_invite_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_staff_member_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_starter_schedule_sheet.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Runs one planner command, refreshes the program on success and shows
/// the error as a notice on failure. Returns whether it succeeded.
///
/// A page that shows the failure where it was pressed passes [onFailed]: it
/// hears null as the command starts, and what went wrong if it fails. A write
/// that may start after [context] is gone brings its [container].
Future<bool> runHostProgramCommand(
  BuildContext context, {
  required String programId,
  required String reason,
  required Future<Object?> Function(ProgramWorkspaceController controller) run,
  String? done,
  ValueChanged<String?>? onFailed,
  ProviderContainer? container,
  AppLocalizations? words,
}) async {
  final l10n = words ?? context.l10n;
  onFailed?.call(null);
  // Captured before the write: the screen may be gone when it finishes. The
  // write and the refresh run through the screen's container.
  final scope = container ?? ProviderScope.containerOf(context, listen: false);
  final logger = scope.read(errorLoggerProvider);
  // Held until [run] ends: with nobody listening the controller goes after its
  // first write, and a command that saves several things fails on the second.
  final held = scope.listen(programWorkspaceControllerProvider, (_, _) {});
  try {
    await run(scope.read(programWorkspaceControllerProvider.notifier));
  } on Object catch (error, stackTrace) {
    // Someone, or an earlier save, changed it after this planner opened it.
    // The server keeps the newer one, which is an answer and not a fault.
    if (backendCallableErrorIdentity(error)?.code == 'aborted') {
      if (onFailed != null) {
        onFailed(l10n.hostProgramChangedMeanwhile);
      } else if (context.mounted) {
        showCatchNotice(
          context,
          l10n.hostProgramChangedMeanwhile,
          tone: CatchNoticeTone.danger,
        );
      }
      return false;
    }
    logger.logError(error, stackTrace, reason: reason);
    if (onFailed != null) {
      onFailed(
        appErrorMessage(error, l10n: l10n, context: AppErrorContext.event),
      );
    } else if (context.mounted) {
      showCatchNoticeError(context, error, errorContext: AppErrorContext.event);
    }
    return false;
  } finally {
    held.close();
  }
  refreshHostProgramIn(scope, programId);
  if (done != null && context.mounted) showCatchNotice(context, done);
  return true;
}

/// The same for a sheet that stays open while it saves: null once it worked,
/// else why not. A write that may start once the page is gone brings its own
/// [container] and [words]. Once the sheet is gone the app's own message says it, because
/// nothing else is left to say it in.
Future<String?> runHostProgramSheetCommand(
  BuildContext page,
  BuildContext sheet, {
  required String programId,
  required String reason,
  required Future<Object?> Function(ProgramWorkspaceController controller) run,
  ProviderContainer? container,
  AppLocalizations? words,
  String? done,
}) async {
  String? failure;
  final saved = await runHostProgramCommand(
    page,
    container: container,
    words: words,
    programId: programId,
    reason: reason,
    run: run,
    done: done,
    onFailed: (message) => failure = message,
  );
  if (saved) return null;
  final said = failure;
  if (said != null && !sheet.mounted) {
    if (page.mounted) {
      showCatchNotice(page, said, tone: CatchNoticeTone.danger);
    }
  }
  return failure;
}

/// Opens the phone's share sheet with how [name]'s invite is used: the app,
/// the number to sign in with and the program. The invite is already saved,
/// so a share that fails only asks to try again from the team: [onFailed] hears
/// it, and null as the sharing starts.
Future<void> shareHostProgramInvite(
  BuildContext context, {
  required String programTitle,
  required String phone,
  required ValueChanged<String?> onFailed,
}) async {
  onFailed(null);
  final container = ProviderScope.containerOf(context, listen: false);
  final logger = container.read(errorLoggerProvider);
  final l10n = context.l10n;
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    await container
        .read(externalShareControllerProvider)
        .shareText(
          text: l10n.hostProgramTeamInviteShareText(
            program: programTitle,
            number: phone,
            link: AppConfig.hostAppUrl.toString(),
          ),
          subject: programTitle,
          origin: origin,
        );
  } on Object catch (error, stackTrace) {
    logger.logError(error, stackTrace, reason: 'share a staff invite');
    onFailed(l10n.hostProgramTeamInviteShareFailed);
  }
}

/// Opens [member], where the planner can end their access.
Future<void> openHostProgramStaffMember(
  BuildContext context, {
  required String programId,
  required ProgramStaffMember member,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  await showCatchBottomSheet<bool>(
    context: context,
    builder: (sheet) => HostProgramStaffMemberSheet(
      member: member,
      onRemove: () => runHostProgramSheetCommand(
        context,
        sheet,
        container: container,
        programId: programId,
        reason: 'remove programme staff',
        run: (controller) =>
            controller.revokeStaff(programId: programId, member: member),
      ),
    ),
  );
}

/// Opens one pending invite and does what the planner picks: share it again,
/// or cancel it so it can no longer be used. Someone who joined meanwhile
/// stays on the team, and the notice says so. [onFailed] hears what went wrong,
/// for the person's row.
Future<void> openHostProgramInvite(
  BuildContext context, {
  required String programId,
  required String programTitle,
  required ProgramStaffInvite invite,
  required ValueChanged<String?> onFailed,
}) async {
  final action = await showCatchBottomSheet<HostProgramPendingInviteAction>(
    context: context,
    builder: (_) => HostProgramPendingInviteSheet(invite: invite),
  );
  if (!context.mounted) return;
  switch (action) {
    case null:
      return;
    case HostProgramPendingInviteAction.share:
      return shareHostProgramInvite(
        context,
        programTitle: programTitle,
        phone: invite.phone,
        onFailed: onFailed,
      );
    case HostProgramPendingInviteAction.cancel:
      var changed = true;
      final ok = await runHostProgramCommand(
        context,
        programId: programId,
        reason: 'cancel a programme staff invite',
        onFailed: onFailed,
        run: (controller) async {
          final result = await controller.cancelStaffInvite(
            programId: programId,
            inviteId: invite.id,
          );
          changed = !result.alreadyApplied;
          return result;
        },
      );
      if (!ok || !context.mounted) return;
      showCatchNotice(
        context,
        changed
            ? context.l10n.hostProgramTeamInviteCanceled(name: invite.name)
            : context.l10n.hostProgramTeamInviteUsed(name: invite.name),
      );
  }
}

/// Opens the function sheet, which saves through `upsertProgramFunction`,
/// fenced by the function revision.
Future<void> editHostProgramFunction(
  BuildContext context, {
  required OrganizerProgramSettings program,
  OrganizerFunctionDetail? function,
}) async {
  final saved = context.l10n.hostProgramFunctionSaved;
  // The save goes through the page's own reads, also once the page is gone.
  final container = ProviderScope.containerOf(context, listen: false);
  await showCatchBottomSheet<HostProgramFunctionDraft>(
    context: context,
    builder: (sheet) => HostProgramFunctionSheet(
      program: program,
      function: function,
      onPickVenue: ({current, label}) =>
          pickHostProgramPlace(sheet, current: current, label: label),
      onSave: (draft) => runHostProgramSheetCommand(
        context,
        sheet,
        container: container,
        programId: program.programId,
        reason: 'save a programme function',
        done: saved,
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
    ),
  );
}

/// The map picker, as the place of a function or a hotel.
Future<ProgramVenuePin?> pickHostProgramPlace(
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

/// Opens the starter schedule, which adds its functions one at a time. Returns
/// whether any were added. What could not be added stays in the sheet.
Future<bool> addHostProgramStarterSchedule(
  BuildContext context, {
  required OrganizerProgramSettings program,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.l10n;
  var total = 0;
  await showCatchBottomSheet<List<HostProgramFunctionDraft>>(
    context: context,
    builder: (sheet) => HostProgramStarterScheduleSheet(
      program: program,
      onAdd: (drafts) async {
        var added = 0;
        final error = await runHostProgramSheetCommand(
          context,
          sheet,
          container: container,
          programId: program.programId,
          reason: 'add a programme starter schedule',
          done: l10n.hostProgramStarterAdded(count: total + drafts.length),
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
        total += added;
        if (error != null && added > 0) {
          refreshHostProgramIn(container, program.programId);
        }
        return (added: added, error: error);
      },
    ),
  );
  return total > 0;
}
