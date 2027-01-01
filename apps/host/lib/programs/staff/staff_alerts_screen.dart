import 'dart:async';

import 'package:catch_host_app/programs/staff/staff_alert_controller.dart';
import 'package:catch_host_app/programs/staff/staff_alerts_body.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_door_live_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The alerts for this person's jobs at a program, always night, read
/// through listeners on the `programAlertViews` read model: the app listens
/// only to the alerts stamped for duties the caller holds, and planners and
/// coordinators read every alert, flights included.
/// Take it, Done and Reopen run `resolveProgramAlert`.
class StaffAlertsScreen extends ConsumerStatefulWidget {
  const StaffAlertsScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<StaffAlertsScreen> createState() => _StaffAlertsScreenState();
}

class _StaffAlertsScreenState extends ConsumerState<StaffAlertsScreen> {
  StaffAlertsFilter _filter = StaffAlertsFilter.open;
  final _saving = <String>{};

  /// The alerts whose last action was refused.
  final _failed = <String>{};
  final _kept = StaffKeptRows<ProgramLiveAlert>();
  final _acted = <String, ProgramAlertAction>{};

  void _askAgain() {
    _kept.clear();
    _acted.clear();
  }

  Future<void> _act(ProgramLiveAlert alert, ProgramAlertAction action) async {
    setState(() {
      _saving.add(alert.alertId);
      _failed.remove(alert.alertId);
    });
    final ok = await ref
        .read(hostStaffAlertActionsProvider)
        .resolve(widget.programId, alert, action);
    if (!mounted) return;
    setState(() {
      _saving.remove(alert.alertId);
      if (ok) {
        _acted[alert.alertId] = action;
      } else {
        _failed.add(alert.alertId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final programId = widget.programId;
    final board = catchAsyncStateFromAsyncValue(
      ref.watch(programLiveBoardViewProvider(programId)),
    );
    final title = catchAsyncStateFromAsyncValue(
      ref.watch(programWorkEntryProvider(programId, null)),
    ).value?.value.title;
    final loaded = board.value?.value;
    List<ProgramLiveAlert>? shown;
    if (loaded != null) {
      _kept.show({
        for (final alert in staffAlertsUnder(loaded, _filter))
          alert.alertId: alert,
      });
      final now = {for (final alert in loaded.alerts) alert.alertId: alert};
      shown = [
        for (final MapEntry(:key, :value) in _kept.places.entries)
          now[key] ?? value,
      ];
    }
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('staff-alerts-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: l10n.hostStaffAlertsTitle,
          kicker: title,
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
          live: l10n.hostStaffAlertsLive,
        ),
        body: StaffAlertsBody(
          status: switch (board) {
            CatchAsyncState(hasData: true) => StaffAlertsStatus.content,
            CatchAsyncState(hasError: true) => StaffAlertsStatus.error,
            _ => StaffAlertsStatus.loading,
          },
          board: loaded,
          shown: shown,
          acted: _acted,
          filter: _filter,
          saving: _saving,
          onFilter: (value) => setState(() {
            _filter = value;
            _askAgain();
          }),
          onUpdate: () => setState(_askAgain),
          onAction: (alert, action) => unawaited(_act(alert, action)),
          onRetry: () =>
              ref.invalidate(programLiveBoardStreamProvider(programId)),
        ),
        dock: _failed.isNotEmpty
            ? CatchDock.custom(
                child: CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: l10n.hostStaffAlertsActionFailed,
                ),
              )
            : null,
      ),
    );
  }
}
