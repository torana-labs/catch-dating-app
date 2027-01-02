import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_function_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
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
  /// The changes of this function go out one after the other, so a second one
  /// picked while the first saves is not lost.
  final _changes = WritesInTurn<bool>();

  /// The function's revision after our last change, until the page has it too.
  int _revision = 0;

  /// How many picked invitations are on their way, the last one picked and the
  /// last one saved.
  int _inviting = 0;
  HostProgramInvitation? _picked;
  HostProgramInvitation? _saved;
  bool _canceling = false;

  /// The revision the function was canceled in; 0 if it was not.
  int _canceled = 0;

  /// Why the last change did not go through, and which one it was: the
  /// invitation picked, or null for canceling.
  ({HostProgramInvitation? picked, String why})? _failed;

  /// Keeps why [picked] failed, by its row.
  ValueChanged<String?> _report(HostProgramInvitation? picked) => (why) {
    // A change that starts says nothing about another one that failed.
    if (!mounted || why == null && _failed?.picked != picked) return;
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
          picked: _inviting > 0
              ? _picked
              : (function?.revision ?? 0) < _revision
              ? _saved
              : null,
          // Until the page has it too, a canceled function is still going.
          canceling: _canceling || (function?.revision ?? 0) < _canceled,
          failed: _failed,
          onInvitation: (invitation) => unawaited(_invite(state, invitation)),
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

  Future<void> _invite(
    HostProgramState state,
    HostProgramInvitation invitation,
  ) async {
    final programId = widget.programId;
    final function = state.function(widget.functionId);
    if (function == null) return;
    final invited = [
      for (final guest in state.guests?.guests ?? const <ProgramGuestRow>[])
        if (state.reply(guest, function) != HostProgramReply.notInvited)
          guest.guestId,
    ];
    setState(() {
      _picked = invitation;
      _inviting++;
    });
    final saved = await _change(
      'change who a programme function invites',
      action: invitation,
      picked: invitation,
      (controller) => controller.applyFunctionInvitations(
        programId: programId,
        functionId: function.functionId,
        expectedRevision: max(_revision, function.revision),
        invitationMode: switch (invitation) {
          HostProgramInvitation.everyone => 'allGuests',
          HostProgramInvitation.handPicked => 'selectedGuests',
        },
        selectedGuestIds: invitation == HostProgramInvitation.handPicked
            ? invited
            : null,
      ),
    );
    if (!mounted) return;
    setState(() {
      _inviting--;
      if (saved) _saved = invitation;
    });
  }

  /// Sends one change once those before it are through, also if the page has
  /// closed meanwhile.
  Future<bool> _change(
    String reason,
    Future<ProgramMutationResult> Function(ProgramWorkspaceController) run, {
    required Object action,
    HostProgramInvitation? picked,
  }) {
    final page = context;
    final container = ProviderScope.containerOf(page, listen: false);
    final words = context.l10n;
    final programId = widget.programId;
    return _changes.run(
      action: action,
      () => runHostProgramCommand(
        page,
        container: container,
        words: words,
        programId: programId,
        reason: reason,
        onFailed: _report(picked),
        run: (controller) async {
          final done = await run(controller);
          _revision = done.revision;
          return done;
        },
      ),
    );
  }

  Future<void> _cancel(HostProgramState state) async {
    final programId = widget.programId;
    final function = state.function(widget.functionId);
    if (function == null) return;
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostProgramFunctionCancel(name: function.name),
      message: l10n.hostProgramFunctionCancelBody,
      confirmLabel: l10n.hostProgramFunctionCancelConfirm,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _canceling = true);
    final canceled = await _change(
      'cancel a programme function',
      action: 'cancel',
      (controller) => controller.upsertFunction(
        programId: programId,
        functionId: function.functionId,
        expectedRevision: max(_revision, function.revision),
        name: function.name,
        startsAt: function.startsAt,
        endsAt: function.endsAt,
        venueName: function.venueName,
        status: 'cancelled',
      ),
    );
    if (!mounted) return;
    setState(() {
      _canceling = false;
      if (canceled) _canceled = _revision;
    });
  }
}
