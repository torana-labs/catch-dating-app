import 'dart:async';

import 'package:catch_host_app/door/door_controller.dart' show doorOperationId;
import 'package:catch_host_app/door/door_payment_controller.dart';
import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/staff/staff_door_body.dart';
import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_host_app/programs/staff/staff_operations.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_door_guest_sheet.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_walk_in_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/data/program_door_live_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The door for one function of a program, always night: how many are
/// in, the guests by Expected, In and Walk-ins, and Add a walk-in in the
/// dock under the offline badge.
///
/// It reads the function's door roster (offline from the phone's saved
/// copy). Check in, Undo, Did not come, a changed party size and a walk-in
/// queue door journal operations through the operations outbox; the server
/// folds each through the durable journal, so a replay lands as a
/// duplicate rather than a second check-in.
class StaffDoorScreen extends ConsumerStatefulWidget {
  const StaffDoorScreen({
    super.key,
    required this.programId,
    required this.functionId,
    this.functionName,
  });

  final String programId;
  final String functionId;

  /// The function's name from the route, shown before the roster loads.
  final String? functionName;

  @override
  ConsumerState<StaffDoorScreen> createState() => _StaffDoorScreenState();
}

class _StaffDoorScreenState extends ConsumerState<StaffDoorScreen>
    with StaffOperationsScreen<StaffDoorScreen> {
  final _kept = StaffKeptRows<StaffDoorFilter>();
  var _filter = StaffDoorFilter.expected;
  var _query = '';
  String? _selected;
  var _addingWalkIn = false;

  /// The open sheet's last try failed.
  var _sheetFailed = false;

  /// What this phone recorded per guest. The roster does not say who paid,
  /// so this is what warns before a second payment.
  final _recordedMinor = <String, int>{};

  @override
  String get operationsProgramId => widget.programId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final operations = watchOperations();
    final door = ref.watch(
      programFunctionDoorViewWithSnapshotProvider(
        widget.programId,
        widget.functionId,
      ),
    );
    final state = switch (door) {
      AsyncData(:final value) => StaffDoorState.fromView(
        value.value,
        outbox: operations.outbox,
        filter: _filter,
        query: _query,
        selectedGuestId: _selected,
        kept: _kept,
        savedAt: value.snapshotAt,
      ),
      AsyncError() => const StaffDoorState.error(),
      _ => const StaffDoorState.loading(),
    };
    final view = state.view;
    final currency = _currency(view?.organizerId);
    final selected = state.doorOpen ? state.selected : null;
    final notices = operationsNotices(
      operations,
      savedAt: state.savedAt,
      errorInSheet: _sheetFailed && (_addingWalkIn || selected != null),
    );
    final sheetError = _sheetFailed ? operationsErrorMessage(operations) : null;
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('staff-door-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.live,
          title:
              view?.function.name ??
              widget.functionName ??
              l10n.hostStaffDutyDoor,
          kicker: view == null
              ? null
              : [
                  ?view.function.venueName,
                  AppTimeFormatters.time(view.serverTime.toLocal()),
                ].join(' · '),
          back: CatchTopBarBack(
            label: l10n.hostStaffBackToJobs,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostWorkScreen.path,
            ),
          ),
          live: l10n.hostStaffDoorLive,
        ),
        body: StaffDoorBody(
          state: state,
          saving: acting,
          onFilter: (filter) => setState(() {
            _filter = filter;
            _kept.clear();
          }),
          onSearch: (query) => setState(() {
            _query = query;
            _kept.clear();
          }),
          onUpdate: () => setState(_kept.clear),
          onSelect: (guest) => setState(() {
            _selected = guest.guestId;
            _sheetFailed = false;
          }),
          onCheckIn: (guest) => unawaited(_checkIn(operations, guest)),
          onRetry: () => ref.invalidate(
            programDoorViewStreamProvider(widget.programId, widget.functionId),
          ),
        ),
        overlay: _addingWalkIn
            ? StaffWalkInSheet(
                saving: acting.contains(_walkIn),
                error: sheetError,
                onAdd: (name, party) =>
                    unawaited(_addWalkIn(operations, name, party)),
                onClose: () => setState(() => _addingWalkIn = false),
              )
            : selected == null
            ? null
            : StaffDoorGuestSheet(
                key: ValueKey<String>(selected.guestId),
                guest: selected,
                saving: acting.contains(selected.guestId),
                error: sheetError,
                onCheckIn: (party) =>
                    unawaited(_checkIn(operations, selected, party)),
                onUndo: () =>
                    unawaited(_door(operations, selected, 'undoCheckIn')),
                onNoShow: () =>
                    unawaited(_door(operations, selected, 'markNoShow')),
                onPayment: selected.invited || currency == null
                    ? null
                    : () => unawaited(_recordPayment(selected, currency)),
                onClose: () => setState(() => _selected = null),
              ),
        dock: state.doorOpen
            ? CatchDock(
                placement: CatchDockPlacement.bar,
                header: notices,
                primary: CatchDockAction(
                  label: l10n.hostStaffDoorAddWalkIn,
                  icon: CatchIcons.addPerson,
                  onPressed: () => setState(() {
                    _sheetFailed = false;
                    _addingWalkIn = true;
                  }),
                ),
              )
            : notices == null
            ? null
            : CatchDock.custom(child: notices),
      ),
    );
  }

  /// The currency of the organizer's market, which the server requires; null
  /// until the organizer has loaded, or where Catch has no market.
  String? _currency(String? organizerId) {
    if (organizerId == null) return null;
    final organizer = catchAsyncStateFromAsyncValue(
      ref.watch(watchOrganizerProvider(organizerId)),
    ).value;
    if (organizer == null) return null;
    final market = organizer.locationMarketId;
    return cityOptionByName(
      market.isEmpty ? organizer.location : market,
    )?.currencyCode;
  }

  Future<void> _recordPayment(ProgramDoorGuest guest, String currency) async {
    final payments = ref.read(doorPaymentControllerProvider);
    final operationId = doorOperationId(guest.guestId);
    final recorded = await showDoorPaymentSheet(
      context,
      guestName: guest.displayName,
      currency: currency,
      paidMinor: _recordedMinor[guest.guestId],
      onRecord: (entry) => payments.recordForProgram(
        programId: widget.programId,
        functionId: widget.functionId,
        guestId: guest.guestId,
        entry: entry,
        clientOperationId: operationId,
      ),
    );
    if (recorded == null) return;
    _recordedMinor.update(
      guest.guestId,
      (minor) => minor + recorded.entry.amountMinor,
      ifAbsent: () => recorded.entry.amountMinor,
    );
  }

  /// Checks the guest in with everyone expected, or with the [party] that
  /// came, which is corrected first.
  Future<void> _checkIn(
    StaffOperations operations,
    ProgramDoorGuest guest, [
    int? party,
  ]) => _run(operations, guest.guestId, (controller) async {
    if (party != null && party != (guest.partySize ?? 1)) {
      final adjusted = await controller.doorAction(
        functionId: widget.functionId,
        guestId: guest.guestId,
        action: 'partySizeAdjust',
        partySize: party,
      );
      if (!adjusted) return false;
    }
    return controller.doorAction(
      functionId: widget.functionId,
      guestId: guest.guestId,
      action: 'checkIn',
    );
  });

  Future<void> _door(
    StaffOperations operations,
    ProgramDoorGuest guest,
    String action,
  ) => _run(
    operations,
    guest.guestId,
    (controller) => controller.doorAction(
      functionId: widget.functionId,
      guestId: guest.guestId,
      action: action,
    ),
  );

  Future<void> _addWalkIn(
    StaffOperations operations,
    String name,
    int party,
  ) async {
    final added = await _run(
      operations,
      _walkIn,
      (controller) => controller.walkIn(
        functionId: widget.functionId,
        displayName: name,
        partySize: party,
      ),
    );
    if (added && mounted) {
      setState(() {
        _addingWalkIn = false;
        _filter = StaffDoorFilter.walkIns;
        _kept.clear();
      });
    }
  }

  /// Runs a door change for [id]; the guest's sheet closes once it is kept.
  Future<bool> _run(
    StaffOperations operations,
    String id,
    Future<bool> Function(ProgramOperationsController controller) command,
  ) async {
    setState(() => _sheetFailed = false);
    final done = await act(id, operations.accountId, command);
    if (!mounted) return done;
    setState(() {
      _sheetFailed = !done;
      if (done && _selected == id) _selected = null;
    });
    return done;
  }

  /// What is being saved while a walk-in is added.
  static const _walkIn = 'walk-in';
}
