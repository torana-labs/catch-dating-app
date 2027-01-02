import 'dart:async';

import 'package:catch_host_app/programs/staff/staff_arrivals_body.dart';
import 'package:catch_host_app/programs/staff/staff_arrivals_state.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_host_app/programs/staff/staff_operations.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_arrival_sheet.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_projection_lifetime.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_access_policy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_arrival_row.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The airport greeter's curb for one pickup point, always night: who is
/// out, who needs someone, who is still landing, and Open dispatch for a
/// dispatcher.
///
/// It reads the arrivals roster (offline from the phone's saved copy, shown
/// with its time). Claim, Let go, Ready and Flag a problem queue a readiness
/// observation through the operations outbox, which replays it with the
/// same operation id when the phone is back online.
class StaffArrivalsScreen extends ConsumerStatefulWidget {
  const StaffArrivalsScreen({
    super.key,
    required this.programId,
    required this.pickupPointId,
    required this.stationLabel,
  });

  final String programId;
  final String? pickupPointId;

  /// The pickup point's name, carried by the route so the bar reads it
  /// before the roster arrives.
  final String stationLabel;

  @override
  ConsumerState<StaffArrivalsScreen> createState() =>
      _StaffArrivalsScreenState();
}

class _StaffArrivalsScreenState extends ConsumerState<StaffArrivalsScreen>
    with StaffOperationsScreen<StaffArrivalsScreen> {
  String? _openLegId;
  final _kept = StaffKeptRows<StaffArrivalPlace>();

  @override
  String get operationsProgramId => widget.programId;

  @override
  String? get operationsPickupPointId => widget.pickupPointId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final operations = watchOperations();
    final roster = catchAsyncStateFromAsyncValue(
      ref.watch(
        programArrivalsRosterViewProvider(
          widget.programId,
          widget.pickupPointId,
        ),
      ),
    );
    final state = switch (roster) {
      CatchAsyncState(hasData: true, :final value?) =>
        StaffArrivalsState.fromRoster(
          value.value,
          outbox: operations.outbox,
          kept: _kept,
          savedAt: value.snapshotAt,
        ),
      CatchAsyncState(hasError: true) => const StaffArrivalsState.error(),
      _ => const StaffArrivalsState.loading(),
    };
    final notices = operationsNotices(operations, savedAt: state.savedAt);
    final access = catchAsyncStateFromAsyncValue(
      ref.watch(programWorkEntryProvider(widget.programId, null)),
    ).value?.value;
    final canDispatch =
        widget.pickupPointId != null &&
        access != null &&
        canReadProgramStation(
          access,
          widget.pickupPointId,
          dispatch: true,
          now: ref.read(programProjectionClockProvider)(),
        );
    saving.settle(
      (id) => switch (state.arrivals
          .where((arrival) => arrival.row.legId == id)
          .firstOrNull) {
        final arrival? => _look(arrival.row),
        null => null,
      },
    );
    final open = state.arrivals
        .where((arrival) => arrival.row.legId == _openLegId)
        .firstOrNull;
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('staff-arrivals-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title: widget.stationLabel,
          kicker: switch (state.generatedAt) {
            final at? => l10n.hostStaffArrivalsKicker(
              time: AppTimeFormatters.time(at.toLocal()),
            ),
            null => l10n.hostStaffArrivalsKickerPlain,
          },
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
        ),
        body: StaffArrivalsBody(
          state: state,
          now: ref.read(programProjectionClockProvider)(),
          onMove: (row, move) => unawaited(_move(operations, row, move)),
          onOpen: (row) => setState(() => _openLegId = row.legId),
          onUpdate: () => setState(_kept.clear),
          saving: saving.ids,
          onRetry: () => ref.invalidate(
            programArrivalsStreamProvider(
              widget.programId,
              widget.pickupPointId,
            ),
          ),
        ),
        overlay: open == null
            ? null
            : StaffArrivalSheet(
                now: ref.read(programProjectionClockProvider)(),
                row: open.row,
                blocked: open.blocked || saving.ids.contains(open.row.legId),
                onMove: (move) {
                  setState(() => _openLegId = null);
                  unawaited(_move(operations, open.row, move));
                },
                onClose: () => setState(() => _openLegId = null),
              ),
        // A page that failed asks for one thing. The cars have a row of their
        // own among the jobs.
        dock: canDispatch && state.status != StaffArrivalsStatus.error
            ? CatchDock(
                placement: CatchDockPlacement.bar,
                header: notices == null
                    ? null
                    : StaffOperationsNoticeList(notices),
                primary: CatchDockAction(
                  label: l10n.hostStaffArrivalsOpenDispatch(
                    count: state.curbParties,
                  ),
                  icon: CatchIcons.taxi,
                  onPressed: () => context.pushNamed(
                    Routes.hostWorkDispatchScreen.name,
                    pathParameters: {
                      'programId': widget.programId,
                      'pickupPointId': widget.pickupPointId!,
                    },
                    queryParameters: {'station': widget.stationLabel},
                  ),
                ),
              )
            : notices == null
            ? null
            : CatchDock.custom(child: StaffOperationsNoticeList(notices)),
      ),
    );
  }

  Future<void> _move(
    StaffOperations operations,
    ArrivalsRosterRow row,
    StaffArrivalMove move,
  ) => act(
    row.legId,
    operations.accountId,
    (controller) => controller.observe(row, staffArrivalWireAction(move)),
    before: _look(row),
  );

  /// What a move changes about a party.
  static Object _look(ArrivalsRosterRow row) =>
      (row.revision, row.readiness, row.claimedByMe, row.claimedByDisplay);
}
