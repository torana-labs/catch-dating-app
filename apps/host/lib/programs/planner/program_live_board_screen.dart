import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_live_board_body.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/staff/staff_alert_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_door_live_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The live board (RbProgLiveBoard), always night, read through listeners
/// on the `programAlertViews` and `programTravelCountViews` read models and
/// the program's functions. Alert actions run `resolveProgramAlert`; All
/// alerts opens the staff Alerts screen; the top bar plans a message.
class HostProgramLiveBoardScreen extends ConsumerStatefulWidget {
  const HostProgramLiveBoardScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramLiveBoardScreen> createState() =>
      _HostProgramLiveBoardScreenState();
}

class _HostProgramLiveBoardScreenState
    extends ConsumerState<HostProgramLiveBoardScreen> {
  String? _busy;

  Future<void> _act(ProgramLiveAlert alert, ProgramAlertAction action) async {
    final l10n = context.l10n;
    setState(() => _busy = alert.alertId);
    final ok = await ref
        .read(hostStaffAlertActionsProvider)
        .resolve(widget.programId, alert, action);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!ok) {
      showCatchNotice(
        context,
        l10n.hostStaffAlertsActionFailed,
        tone: CatchNoticeTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final programId = widget.programId;
    final program = ref.watch(hostProgramControllerProvider(programId));
    final board = catchAsyncStateFromAsyncValue(
      ref.watch(programLiveBoardViewProvider(programId)),
    );
    final loaded = board.value?.value;
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: programFormat(program.program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-live-board-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          title: program.program?.title ?? l10n.hostProgramLiveTitle,
          live: l10n.hostProgramLiveBadge,
          button: CatchTopBarButton(
            key: const ValueKey<String>('host-programme-live-message'),
            label: l10n.hostProgramLiveMessage,
            icon: CatchIcons.send,
            // A phone keeps the program's title whole.
            compact: CatchTopBarButtonMode.icon,
            onPressed: () => openHostProgramPage(
              context,
              programId,
              HostProgramPage.message,
            ),
          ),
        ),
        body: HostProgramLiveBoardBody(
          status: hostProgramStatusOf(board),
          error: board.error,
          board: loaded,
          busyAlertId: _busy,
          onAction: (alert, action) => unawaited(_act(alert, action)),
          onAllAlerts: () => context.pushNamed(
            Routes.hostWorkAttentionScreen.name,
            pathParameters: {'programId': programId},
          ),
          onRetry: () =>
              ref.invalidate(programLiveBoardStreamProvider(programId)),
        ),
      ),
    );
  }
}
