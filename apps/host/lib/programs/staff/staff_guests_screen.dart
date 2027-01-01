import 'dart:async';

import 'package:catch_host_app/programs/planner/program_guest_commands.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_host_app/programs/staff/staff_guests_body.dart';
import 'package:catch_host_app/programs/staff/staff_guests_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_guest_directory_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The guest list for program staff on the work shell (Guests on their
/// jobs): every household with its members and their answer for each
/// function, the guests with no household and the guest groups.
///
/// It reads `getProgramWorkAccess` (not the manager-only organizer read)
/// and the live guest list. Anyone who may open it (a manager or the guest
/// relations duty) changes a guest's answers through
/// `recordProgramFunctionRsvp`; the guest relations and communications
/// duties send a household's RSVP link (`issueProgramHouseholdRsvpLink`,
/// then the share sheet); a manager or a coordinator adds guests and edits
/// groups with their hotels. Others see the access notice.
class StaffGuestsScreen extends ConsumerStatefulWidget {
  const StaffGuestsScreen({super.key, required this.programId, this.now});

  final String programId;

  /// Replaces the wall clock in tests and captures.
  final DateTime Function()? now;

  @override
  ConsumerState<StaffGuestsScreen> createState() => _StaffGuestsScreenState();
}

class _StaffGuestsScreenState extends ConsumerState<StaffGuestsScreen> {
  final _links = WritesInTurn<void>();
  final _sharing = <String>{};
  final _linkFailures = <String, String>{};

  /// Makes the household's link and opens the phone's share sheet for it. The
  /// next household pressed waits until that sheet is closed.
  Future<void> _shareLink(ProgramHouseholdRow household) {
    setState(() {
      _sharing.add(household.householdId);
      _linkFailures.remove(household.householdId);
    });
    return _links.run(
      () => _shareLinkNow(household),
      action: household.householdId,
    );
  }

  Future<void> _shareLinkNow(ProgramHouseholdRow household) async {
    if (!mounted) return;
    final l10n = context.l10n;
    final subject = l10n.programsGuestsRsvpLinkSubject(
      household: household.label,
    );
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    // Captured before the await: the screen may close while the link is
    // made, and the error still needs logging.
    final logger = ref.read(errorLoggerProvider);
    try {
      // provider-graph: ownership-widget-async:_StaffGuestsScreenState._shareLinkNow:await:programWorkspaceControllerProvider.issueHouseholdRsvpLink watch CAT156 -- The workspace controller issues the RSVP link and owns its error; the widget holds a local sharing flag while the share sheet opens. Move the flag into the controller in the CAT156 migration.
      final link = await ref
          .read(programWorkspaceControllerProvider.notifier)
          .issueHouseholdRsvpLink(
            programId: widget.programId,
            householdId: household.householdId,
          );
      final url = AppConfig.publicSiteUrl.resolve(
        '/rsvp/${Uri.encodeComponent(link.token)}',
      );
      // The share sheet belongs to this screen; skip it once it is gone.
      if (!mounted) return;
      // provider-graph: ownership-widget-async:_StaffGuestsScreenState._shareLinkNow:await:externalShareControllerProvider.shareText watch CAT156 -- Sharing the issued link through the platform share controller; mechanical share-sheet feedback under the same local sharing flag.
      await ref
          .read(externalShareControllerProvider)
          .shareText(text: url.toString(), subject: subject, origin: origin);
    } on Object catch (error, stackTrace) {
      logger.logError(error, stackTrace, reason: 'share a household RSVP link');
      if (mounted) {
        setState(
          () => _linkFailures[household.householdId] = appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing.remove(household.householdId));
    }
  }

  void _retry() {
    final programId = widget.programId;
    ref
      ..invalidate(programWorkEntryProvider(programId, null))
      ..invalidate(programGuestDirectoryStreamProvider(programId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final programId = widget.programId;
    final now = widget.now?.call() ?? DateTime.now();
    final accessValue = catchAsyncStateFromAsyncValue(
      ref.watch(programWorkEntryProvider(programId, null)),
    );
    final guestsValue = catchAsyncStateFromAsyncValue(
      ref.watch(programGuestListProvider(programId)),
    );
    final access = accessValue.value?.value;
    final manages =
        access != null &&
        (access.isManager ||
            access.hasDuty(ProgramStaffDuty.programCoordinator, now: now));
    final state = switch ((access, accessValue.error ?? guestsValue.error)) {
      (_, final error?) => StaffGuestsState(
        status: StaffGuestsStatus.error,
        title: access?.title,
        error: error,
      ),
      (final access?, null) => StaffGuestsState.from(
        access: access,
        page: guestsValue.value,
        now: now,
        groups: manages
            ? catchAsyncStateFromAsyncValue(
                ref.watch(programGuestGroupListProvider(programId)),
              ).value
            : null,
        households: manages
            ? catchAsyncStateFromAsyncValue(
                ref.watch(programHouseholdListProvider(programId)),
              ).value
            : null,
      ),
      (null, null) => const StaffGuestsState(status: StaffGuestsStatus.loading),
    };
    return CatchRoot(
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('staff-guests-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.programsGuestsTitle,
          kicker: state.title,
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
        ),
        body: StaffGuestsBody(
          state: state,
          onRetry: _retry,
          sharing: _sharing,
          linkFailures: _linkFailures,
          onShareLink: (household) => unawaited(_shareLink(household)),
          onEditGuest: (guest) => unawaited(
            openHostProgramGuest(
              context,
              programId: programId,
              guest: guest,
              canManage: state.canManage,
              households: state.allHouseholds,
              groups: state.groups ?? const <ProgramGuestGroupRow>[],
              answers: [
                for (final function in state.functions)
                  HostProgramAnswer(
                    functionId: function.functionId,
                    name: function.name,
                    reply: state.reply(guest, function),
                  ),
              ],
            ),
          ),
          onAddGuests: () => context.pushNamed(
            Routes.hostWorkImportScreen.name,
            pathParameters: {'programId': programId},
          ),
          onEditGroup: (group) => unawaited(
            editHostProgramGroup(
              context,
              programId: programId,
              hotels: state.hotels,
              group: group,
            ),
          ),
        ),
      ),
    );
  }
}
