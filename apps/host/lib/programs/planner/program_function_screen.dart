import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_function_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One function (RbProgFunction): its replies, who it invites, the door
/// and where it is.
///
/// Edit saves through `upsertProgramFunction`; Everyone and Hand-picked
/// run `applyProgramFunctionInvitations` (hand-picked keeps the guests
/// invited now); Cancel this function sets its status to cancelled; Open
/// the door opens the staff door for it.
class HostProgramFunctionScreen extends ConsumerStatefulWidget {
  const HostProgramFunctionScreen({
    super.key,
    required this.programId,
    required this.functionId,
  });

  final String programId;
  final String functionId;

  @override
  ConsumerState<HostProgramFunctionScreen> createState() =>
      _HostProgramFunctionScreenState();
}

class _HostProgramFunctionScreenState
    extends ConsumerState<HostProgramFunctionScreen> {
  bool _busy = false;

  /// Each pick saves after the one before it.
  final _invites = WritesInTurn<void>();
  HostProgramInvitation? _asked;

  /// Why the last change did not go through, and which one it was: the
  /// invitation picked, or null for canceling.
  ({HostProgramInvitation? picked, String why})? _failed;

  /// Keeps why [picked] failed, by its row.
  ValueChanged<String?> _report(HostProgramInvitation? picked) => (why) {
    if (!mounted) return;
    setState(() => _failed = why == null ? null : (picked: picked, why: why));
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramControllerProvider(widget.programId));
    final function = state.function(widget.functionId);
    final program = state.program;
    return CatchRoot(
      format: programFormat(program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-function-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program?.title,
          title: function?.name,
          action: program == null || function == null
              ? null
              : CatchTopBarAction(
                  label: l10n.hostProgramEdit,
                  onPressed: () => unawaited(
                    editHostProgramFunction(
                      context,
                      program: program,
                      function: function,
                    ),
                  ),
                ),
        ),
        body: HostProgramFunctionBody(
          state: state,
          functionId: widget.functionId,
          busy: _busy,
          asked: _asked,
          failed: _failed,
          onInvitation: (invitation) => unawaited(_invite(invitation)),
          onOpenDoor: () => context.pushNamed(
            Routes.hostWorkDoorScreen.name,
            pathParameters: {
              'programId': widget.programId,
              'functionId': widget.functionId,
            },
            queryParameters: {'function': ?function?.name},
          ),
          onCancel: () => unawaited(_cancel(state)),
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramReads(widget.programId)),
        ),
      ),
    );
  }

  Future<void> _invite(HostProgramInvitation invitation) async {
    setState(() => _asked = invitation);
    await _invites.run(() => _saveInvitation(invitation), action: invitation);
    if (mounted && _asked == invitation) setState(() => _asked = null);
  }

  Future<void> _saveInvitation(HostProgramInvitation invitation) async {
    if (!mounted) return;
    final state = ref.read(hostProgramControllerProvider(widget.programId));
    final function = state.function(widget.functionId);
    if (function == null) return;
    final invited = [
      for (final guest in state.guests?.guests ?? const <ProgramGuestRow>[])
        if (state.reply(guest, function) != HostProgramReply.notInvited)
          guest.guestId,
    ];
    setState(() => _busy = true);
    await runHostProgramCommand(
      context,
      programId: widget.programId,
      reason: 'change who a programme function invites',
      onFailed: _report(invitation),
      run: (controller) => controller.applyFunctionInvitations(
        programId: widget.programId,
        functionId: function.functionId,
        expectedRevision: function.revision,
        invitationMode: switch (invitation) {
          HostProgramInvitation.everyone => 'allGuests',
          HostProgramInvitation.handPicked => 'selectedGuests',
        },
        selectedGuestIds: invitation == HostProgramInvitation.handPicked
            ? invited
            : null,
      ),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cancel(HostProgramState state) async {
    final function = state.function(widget.functionId);
    if (function == null || _busy) return;
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostProgramFunctionCancel(name: function.name),
      message: l10n.hostProgramFunctionCancelBody,
      confirmLabel: l10n.hostProgramFunctionCancelConfirm,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    await runHostProgramCommand(
      context,
      programId: widget.programId,
      reason: 'cancel a programme function',
      onFailed: _report(null),
      run: (controller) => controller.upsertFunction(
        programId: widget.programId,
        functionId: function.functionId,
        expectedRevision: function.revision,
        name: function.name,
        startsAt: function.startsAt,
        endsAt: function.endsAt,
        venueName: function.venueName,
        status: 'cancelled',
      ),
    );
    if (mounted) setState(() => _busy = false);
  }
}
