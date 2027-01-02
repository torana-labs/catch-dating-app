import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_guest_commands.dart';
import 'package:catch_host_app/programs/planner/program_household_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One household (RbProgHousehold): who is in it and what each of them
/// answered.
///
/// Send their link again mints the household RSVP token with
/// `issueProgramHouseholdRsvpLink` and hands the link to the share sheet;
/// Call opens the phone. Tapping a member opens their answers for every
/// function, with their details one tap further. Edit household changes its
/// name, who is in it and who gets the link.
class HostProgramHouseholdScreen extends ConsumerStatefulWidget {
  const HostProgramHouseholdScreen({
    super.key,
    required this.programId,
    required this.householdId,
  });

  final String programId;
  final String householdId;

  @override
  ConsumerState<HostProgramHouseholdScreen> createState() =>
      _HostProgramHouseholdScreenState();
}

class _HostProgramHouseholdScreenState
    extends ConsumerState<HostProgramHouseholdScreen> {
  bool _sending = false;
  String? _linkError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramControllerProvider(widget.programId));
    final household = state.guests == null
        ? null
        : state.household(widget.householdId);
    // Kept read so a member's details can offer every group.
    ref.watch(programGuestGroupListProvider(widget.programId));
    final archived = state.program?.status == ProgramStatus.archived;
    return CatchRoot(
      format: programFormat(state.program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-household-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToGuests),
          kicker: state.program?.title,
          title: household?.label,
          action: household == null || archived
              ? null
              : CatchTopBarAction(
                  key: const ValueKey<String>('host-program-household-edit'),
                  label: l10n.hostProgramEdit,
                  onPressed: () => unawaited(
                    editHostProgramHousehold(
                      context,
                      programId: widget.programId,
                      page: state.guests!,
                      household: state.guests!.households
                          .where((row) => row.householdId == household.id)
                          .firstOrNull,
                    ),
                  ),
                ),
        ),
        body: HostProgramHouseholdBody(
          state: state,
          householdId: widget.householdId,
          sending: _sending,
          linkError: _linkError,
          onCall: (phone) => unawaited(
            ref
                .read(externalLinkControllerProvider)
                .open(Uri(scheme: 'tel', path: phone)),
          ),
          onSendLink: household == null || archived
              ? null
              : () => unawaited(_sendLink(household.label)),
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramReads(widget.programId)),
          onEditMember: household == null || archived
              ? null
              : (member) => unawaited(
                  openHostProgramGuest(
                    context,
                    programId: widget.programId,
                    guest: member,
                    answers: hostProgramAnswers(state, member),
                    households: state.guests!.households,
                    groups: _groups(state),
                  ),
                ),
        ),
      ),
    );
  }

  /// Every group, or the ones guests are in until the full list is read.
  List<ProgramGuestGroupRow> _groups(HostProgramState state) =>
      catchAsyncStateFromAsyncValue(
        ref.read(programGuestGroupListProvider(widget.programId)),
      ).value ??
      state.guests?.groups ??
      const [];

  Future<void> _sendLink(String label) async {
    final subject = context.l10n.hostProgramHouseholdLinkSubject(
      household: label,
    );
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final logger = ref.read(errorLoggerProvider);
    final l10n = context.l10n;
    setState(() {
      _sending = true;
      _linkError = null;
    });
    try {
      // provider-graph: ownership-widget-async:_HostProgramHouseholdScreenState._sendLink:await:programWorkspaceControllerProvider.issueHouseholdRsvpLink watch CAT156 -- The workspace controller issues the RSVP link and owns its error; the widget holds a local sending flag while the share sheet opens. Move the flag into the controller in the CAT156 migration.
      final link = await ref
          .read(programWorkspaceControllerProvider.notifier)
          .issueHouseholdRsvpLink(
            programId: widget.programId,
            householdId: widget.householdId,
          );
      final url = AppConfig.publicSiteUrl.resolve(
        '/rsvp/${Uri.encodeComponent(link.token)}',
      );
      // The share sheet belongs to this screen; skip it once it is gone.
      if (!mounted) return;
      // provider-graph: ownership-widget-async:_HostProgramHouseholdScreenState._sendLink:await:externalShareControllerProvider.shareText watch CAT156 -- Sharing the issued link through the platform share controller; mechanical share-sheet feedback under the same local sending flag.
      await ref
          .read(externalShareControllerProvider)
          .shareText(text: url.toString(), subject: subject, origin: origin);
    } on Object catch (error, stackTrace) {
      logger.logError(error, stackTrace, reason: 'send a household RSVP link');
      if (mounted) {
        setState(
          () => _linkError = appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
