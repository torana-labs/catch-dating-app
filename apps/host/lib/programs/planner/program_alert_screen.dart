import 'dart:async';

import 'package:catch_host_app/programs/planner/program_alert_body.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_team_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A staff alert: the one [momentId] names, or the ready-made late arrival
/// alert. Turning it on saves and arms the moment; turning it off saves it
/// as a draft, which never fires.
class HostProgramAlertScreen extends ConsumerStatefulWidget {
  const HostProgramAlertScreen({
    super.key,
    required this.programId,
    this.momentId,
  });

  final String programId;
  final String? momentId;

  @override
  ConsumerState<HostProgramAlertScreen> createState() =>
      _HostProgramAlertScreenState();
}

class _HostProgramAlertScreenState
    extends ConsumerState<HostProgramAlertScreen> {
  late final String _momentId =
      widget.momentId ??
      ref.read(hostProgramPlannerCommandsProvider.notifier).newMessageId();
  ProgramAlertLevel? _level;
  bool _saving = false;
  String? _error;

  Future<void> _save(
    ProgramStaffAlert alert, {
    required String name,
    required bool turnOn,
  }) async {
    final l10n = context.l10n;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(hostProgramPlannerCommandsProvider.notifier)
          .saveAlert(
            programId: widget.programId,
            momentId: _momentId,
            name: name,
            alert: alert,
            turnOn: turnOn,
          );
      if (!mounted) return;
      hostWorkspaceBack(
        context,
        fallback: context.namedLocation(
          Routes.hostProgramWorkspaceScreen.name,
          pathParameters: {'programId': widget.programId},
        ),
      );
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l10n.hostProgramAlertSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final program = ref.watch(hostProgramControllerProvider(widget.programId));
    final messages = catchAsyncStateFromAsyncValue(
      ref.watch(programPlannedMessagesProvider(widget.programId)),
    );
    final loaded = messages.value;
    final ready = program.status == HostProgramStatus.ready && loaded != null;
    final stored = loaded?.messages
        .where((message) => message.momentId == widget.momentId)
        .firstOrNull;
    final saved = widget.momentId == null
        ? ProgramStaffAlert.lateArrival(title: l10n.hostProgramAlertLateMessage)
        : stored?.alert;
    final alert = ready ? saved?.withLevel(_level ?? saved.level) : null;
    final name = stored?.name ?? l10n.hostProgramAlertLateName;
    final on = switch (stored?.state) {
      null ||
      ProgramMessageState.draft ||
      ProgramMessageState.paused ||
      ProgramMessageState.done => false,
      _ => true,
    };
    final staff = ref
        .watch(hostProgramTeamControllerProvider(widget.programId))
        .value
        ?.staff;
    return CatchRoot(
      format: programFormat(program.program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-alert-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramClose, close: true),
          kicker: program.program?.title,
          title: l10n.hostProgramAlertTitle,
        ),
        dock: alert == null
            ? null
            : CatchDock(
                primary: CatchDockAction(
                  label: on ? l10n.hostProgramSave : l10n.hostProgramAlertOn,
                  loading: _saving,
                  onPressed: _saving || (on && alert.level == saved?.level)
                      ? null
                      : () => unawaited(_save(alert, name: name, turnOn: true)),
                ),
                secondary: on
                    ? CatchDockAction(
                        label: l10n.hostProgramAlertOff,
                        onPressed: _saving
                            ? null
                            : () => unawaited(
                                _save(alert, name: name, turnOn: false),
                              ),
                      )
                    : null,
              ),
        body: alert != null
            ? HostProgramAlertBody(
                alert: alert,
                nobodyGetsIt:
                    staff != null &&
                    !staff.members.any(
                      (member) =>
                          member.status == ProgramStaffStatus.active &&
                          member.duties.any(
                            (duty) => duty.duty == alert.staffDuty,
                          ),
                    ),
                error: _error,
                onLevel: (level) => setState(() => _level = level),
              )
            : ready
            ? CatchPageBody.screen(
                child: CatchErrorState(
                  key: const ValueKey<String>('host-programme-alert-missing'),
                  title: l10n.hostProgramAlertMissingTitle,
                  message: l10n.hostProgramMessageMissingBody,
                  actions: const [CatchErrorBackButton()],
                ),
              )
            : HostProgramStateBody(
                status: messages.error != null
                    ? HostProgramStatus.error
                    : program.status,
                title: l10n.loadFailedThisMessage,
                error: messages.error ?? program.error,
                shape: CatchSkeletonBlock.form,
                onRetry: () {
                  ref
                      .read(hostProgramReadActionsProvider)
                      .refresh(hostProgramReads(widget.programId));
                  ref.invalidate(
                    programPlannedMessagesProvider(widget.programId),
                  );
                },
              ),
      ),
    );
  }
}
