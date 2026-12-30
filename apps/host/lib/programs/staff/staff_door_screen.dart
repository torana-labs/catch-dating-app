import 'dart:async';

import 'package:catch_host_app/door/door_controller.dart' show doorOperationId;
import 'package:catch_host_app/door/door_payment_controller.dart';
import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_host_app/programs/staff/staff_door_body.dart';
import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_host_app/programs/staff/staff_operations.dart';
import 'package:catch_host_app/programs/staff/staff_read_retention.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_walk_in_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/device/connectivity_service.dart';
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
  final _walkInName = TextEditingController();
  var _filter = StaffDoorFilter.expected;
  var _query = '';
  String? _selected;
  var _party = 1;
  var _addingWalkIn = false;
  var _walkInParty = 1;

  /// What this phone recorded per guest. The roster does not say who paid,
  /// so this is what warns before a second payment.
  final _recordedMinor = <String, int>{};

  @override
  String get operationsProgramId => widget.programId;

  @override
  void dispose() {
    _walkInName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final operations = watchOperations();
    final offline = ref.watch(isObviouslyOfflineProvider);
    final door = staffReadState(
      ref.watch(
        programFunctionDoorViewWithSnapshotProvider(
          widget.programId,
          widget.functionId,
        ),
      ),
    );
    final state = switch (door) {
      CatchAsyncState(hasData: true, :final value?) => StaffDoorState(
        status: StaffDoorStatus.content,
        view: value.value,
        outbox: operations.outbox,
        filter: _filter,
        query: _query,
        selectedGuestId: _selected,
        savedAt: value.snapshotAt,
      ),
      CatchAsyncState(:final error?) => StaffDoorState.error(error),
      _ => const StaffDoorState.loading(),
    };
    final view = state.view;
    final currency = _currency(view?.organizerId);
    final errorMessage = operationsErrorMessage(operations);
    final pending = operations.outbox.pendingCount;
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
          party: _party,
          notices:
              StaffOperationsNoticeList.shows(
                outbox: operations.outbox,
                savedAt: state.savedAt,
                errorMessage: errorMessage,
              )
              ? StaffOperationsNoticeList(
                  savedAt: state.savedAt,
                  outbox: operations.outbox,
                  busy: operations.busy,
                  errorMessage: errorMessage,
                  onSync: () => syncOperations(operations),
                  onReview: () => reviewOperations(operations),
                  onSaveCopy: saveCopyOf(operations),
                )
              : null,
          onFilter: (filter) => setState(() {
            _filter = filter;
            _selected = null;
          }),
          onSearch: (query) => setState(() => _query = query),
          onSelect: (guest) => setState(() {
            _selected = _selected == guest.guestId ? null : guest.guestId;
            _party = guest.partySize ?? 1;
          }),
          onParty: (party) => setState(() => _party = party),
          onCheckIn: (guest, party) =>
              unawaited(_checkIn(operations, guest, party)),
          onUndo: (guest) => unawaited(_door(operations, guest, 'undoCheckIn')),
          onNoShow: (guest) =>
              unawaited(_door(operations, guest, 'markNoShow')),
          onWalkInPayment: currency == null
              ? null
              : (guest) => unawaited(_recordPayment(guest, currency)),
          onRetry: () => ref.invalidate(
            programDoorViewStreamProvider(widget.programId, widget.functionId),
          ),
        ),
        overlay: _addingWalkIn
            ? StaffWalkInSheet(
                name: _walkInName,
                onNameChanged: (_) => setState(() {}),
                party: _walkInParty,
                onParty: (party) => setState(() => _walkInParty = party),
                busy: operations.busy,
                onAdd: () => unawaited(_addWalkIn(operations)),
                onClose: () => setState(() => _addingWalkIn = false),
              )
            : null,
        dock: state.doorOpen
            ? CatchDock(
                placement: CatchDockPlacement.bar,
                header: pending > 0 || offline
                    ? CatchBadge(
                        key: const ValueKey<String>('staff-door-sync'),
                        label: offline
                            ? l10n.hostStaffDoorOffline(count: pending)
                            : l10n.hostStaffDoorToSync(count: pending),
                        tone: CatchBadgeTone.warning,
                        icon: CatchIcons.offline,
                      )
                    : null,
                primary: CatchDockAction(
                  label: l10n.hostStaffDoorAddWalkIn,
                  icon: CatchIcons.addPerson,
                  onPressed: () => setState(() {
                    _walkInName.clear();
                    _walkInParty = 1;
                    _addingWalkIn = true;
                  }),
                ),
              )
            : null,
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

  /// Adjusts the party size first when more or fewer came, then checks
  /// the guest in.
  Future<void> _checkIn(
    StaffOperations operations,
    ProgramDoorGuest guest,
    int party,
  ) async {
    final controller = operationsController(operations.accountId);
    if (controller == null) return;
    if (party != (guest.partySize ?? 1)) {
      final adjusted = await controller.doorAction(
        functionId: widget.functionId,
        guestId: guest.guestId,
        action: 'partySizeAdjust',
        partySize: party,
      );
      if (!adjusted || !mounted) return;
    }
    final checkedIn = await controller.doorAction(
      functionId: widget.functionId,
      guestId: guest.guestId,
      action: 'checkIn',
    );
    if (checkedIn && mounted) setState(() => _selected = null);
  }

  Future<void> _door(
    StaffOperations operations,
    ProgramDoorGuest guest,
    String action,
  ) async {
    final done =
        await operationsController(operations.accountId)?.doorAction(
          functionId: widget.functionId,
          guestId: guest.guestId,
          action: action,
        ) ??
        false;
    if (done && mounted) setState(() => _selected = null);
  }

  Future<void> _addWalkIn(StaffOperations operations) async {
    final name = _walkInName.text.trim();
    if (name.isEmpty) return;
    final added =
        await operationsController(operations.accountId)?.walkIn(
          functionId: widget.functionId,
          displayName: name,
          partySize: _walkInParty,
        ) ??
        false;
    if (added && mounted) {
      setState(() {
        _addingWalkIn = false;
        _filter = StaffDoorFilter.walkIns;
      });
    }
  }
}
