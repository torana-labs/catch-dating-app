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
/// that may start after [context] is gone brings its [container] and [words].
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
  // Without words where the write starts after its page is gone: nobody is left
  // to tell.
  final l10n = words ?? (context.mounted ? context.l10n : null);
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
    final changed = backendCallableErrorIdentity(error)?.code == 'aborted';
    if (changed) {
      // So opening it again shows the newer one.
      refreshHostProgramIn(scope, programId);
    } else {
      logger.logError(error, stackTrace, reason: reason);
    }
    if (onFailed != null) {
      if (l10n != null) {
        onFailed(
          changed
              ? l10n.hostProgramChangedMeanwhile
              : appErrorMessage(
                  error,
                  l10n: l10n,
                  context: AppErrorContext.event,
                ),
        );
      }
    } else if (context.mounted) {
      if (changed) {
        showCatchNotice(
          context,
          context.l10n.hostProgramChangedMeanwhile,
          tone: CatchNoticeTone.danger,
        );
      } else {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.event,
        );
      }
    }
    return false;
  } finally {
    held.close();
  }
  refreshHostProgramIn(scope, programId);
  if (done != null && context.mounted) showCatchNotice(context, done);
  return true;
}

/// Runs one write of a sheet and answers null, or why it failed. [done] is
/// what the app says once it worked.
typedef HostProgramSheetSave =
    Future<String?> Function(
      String reason,
      Future<Object?> Function(ProgramWorkspaceController controller) run, {
      String Function()? done,
    });

/// Opens a sheet that stays open while it saves. [builder] hands it the way to
/// do that, which also works once the page is gone. Once the sheet is gone the
/// app's own message says what failed, because nothing else is left to say it
/// in.
Future<T?> showHostProgramSheet<T>(
  BuildContext page, {
  required String programId,
  required Widget Function(BuildContext sheet, HostProgramSheetSave save)
  builder,
}) {
  final container = ProviderScope.containerOf(page, listen: false);
  final words = page.l10n;
  return showCatchBottomSheet<T>(
    context: page,
    builder: (sheet) => builder(sheet, (reason, run, {done}) async {
      String? failure;
      final saved = await runHostProgramCommand(
        page,
        container: container,
        words: words,
        programId: programId,
        reason: reason,
        run: run,
        onFailed: (message) => failure = message,
      );
      if (!page.mounted) return failure;
      if (saved && done != null) showCatchNotice(page, done());
      if (failure case final why? when !sheet.mounted) {
        showCatchNotice(page, why, tone: CatchNoticeTone.danger);
      }
      return failure;
    }),
  );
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
}) => showHostProgramSheet<void>(
  context,
  programId: programId,
  builder: (_, save) => HostProgramStaffMemberSheet(
    member: member,
    onRemove: () => save(
      'remove programme staff',
      (controller) =>
          controller.revokeStaff(programId: programId, member: member),
    ),
  ),
);

/// Opens one pending invite, to share it again or cancel it so it can no
/// longer be used. Someone who joined meanwhile stays on the team, and the
/// notice says so.
Future<void> openHostProgramInvite(
  BuildContext context, {
  required String programId,
  required ProgramStaffInvite invite,
  required VoidCallback onShare,
}) {
  final l10n = context.l10n;
  return showHostProgramSheet<void>(
    context,
    programId: programId,
    builder: (_, save) => HostProgramPendingInviteSheet(
      invite: invite,
      onShare: onShare,
      onCancel: () {
        var used = false;
        return save(
          'cancel a programme staff invite',
          (controller) async {
            final result = await controller.cancelStaffInvite(
              programId: programId,
              inviteId: invite.id,
            );
            used = result.alreadyApplied;
            return result;
          },
          done: () => used
              ? l10n.hostProgramTeamInviteUsed(name: invite.name)
              : l10n.hostProgramTeamInviteCanceled(name: invite.name),
        );
      },
    ),
  );
}

/// Opens the function sheet, which saves through `upsertProgramFunction`,
/// fenced by the function revision.
Future<void> editHostProgramFunction(
  BuildContext context, {
  required OrganizerProgramSettings program,
  OrganizerFunctionDetail? function,
}) {
  final saved = context.l10n.hostProgramFunctionSaved;
  return showHostProgramSheet<void>(
    context,
    programId: program.programId,
    builder: (sheet, save) => HostProgramFunctionSheet(
      program: program,
      function: function,
      onPickVenue: ({current, label}) =>
          pickHostProgramPlace(sheet, current: current, label: label),
      onSave: (draft) => save(
        'save a programme function',
        (controller) => controller.upsertFunction(
          programId: program.programId,
          functionId: function?.functionId,
          expectedRevision: function?.revision,
          name: draft.name,
          venueName: draft.venue,
          startsAt: draft.startsAt,
          endsAt: draft.endsAt,
          details: draft.details,
        ),
        done: () => saved,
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
  Future<Object?>? adding;
  await showHostProgramSheet<void>(
    context,
    programId: program.programId,
    builder: (_, save) {
      Future<String?> add(
        List<HostProgramFunctionDraft> drafts, {
        required ValueChanged<int> wentIn,
      }) async {
        final before = total;
        final error = await save('add a programme starter schedule', (
          controller,
        ) async {
          for (final draft in drafts) {
            await controller.upsertFunction(
              programId: program.programId,
              name: draft.name,
              venueName: draft.venue,
              startsAt: draft.startsAt,
              endsAt: draft.endsAt,
              details: draft.details,
            );
            total++;
          }
          return null;
        }, done: () => l10n.hostProgramStarterAdded(count: total));
        final added = total - before;
        if (error == null || added == 0) return error;
        refreshHostProgramIn(container, program.programId);
        wentIn(added);
        return l10n.hostProgramStarterPartial(
          count: added,
          total: drafts.length,
          why: error,
        );
      }

      return HostProgramStarterScheduleSheet(
        program: program,
        onAdd: (drafts, {required wentIn}) =>
            adding = add(drafts, wentIn: wentIn),
      );
    },
  );
  // Swiped away while it adds, the rest still goes in.
  await adding;
  return total > 0;
}
