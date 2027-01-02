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
import 'package:catch_host_app/programs/staff/widgets/staff_operations_notice_list.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_walk_in_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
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

  /// The walk-in being added; null while none is. Each has a name of its own,
  /// so one still being saved never closes the next.
  String? _walkIn;
  var _walkIns = 0;

  /// Who that walk-in is, when it stands in for a guest on the list.
  ({String guestId, String name, int party})? _walkInFor;

  /// The guest or walk-in whose last try failed.
  String? _failed;

  /// What this phone recorded per guest. The roster does not say who paid,
  /// so this is what warns before a second payment.
  final _recordedMinor = <String, int>{};

  var _guestNames = const <String, String>{};

  /// Refused check-ins of guests who are in, each taken away once.
  final _settled = <String>{};

  @override
  String get operationsProgramId => widget.programId;

  @override
  Map<String, String> get operationsGuestNames => _guestNames;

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
    _guestNames = {
      for (final guest in state.guests) guest.guestId: guest.displayName,
    };
    final accountId = operations.accountId;
    for (final (:guestId, :operationId) in state.settledCheckIns) {
      if (accountId == null || !_settled.add(operationId)) continue;
      scheduleMicrotask(() {
        if (mounted) {
          unawaited(
            operationsController(
              accountId,
            )?.dismissReview(operationId, keepsError: _failed != guestId),
          );
        }
      });
    }
    final view = state.view;
    final currency = _currency(view?.organizerId);
    final selected = state.doorOpen ? state.selected : null;
    final openSheet = _walkIn ?? selected?.guestId;
    final failedHere = openSheet != null && _failed == openSheet;
    // A change that was refused after its sheet closed, or while this phone was
    // offline, says why over its guest too.
    final refused = selected == null
        ? null
        : operations.outbox
              .refusedForDoorGuest(widget.functionId, selected.guestId)
              .firstOrNull;
    // Who never answered has no place at this door yet, so the server refuses
    // every try for them, and a walk-in is what works.
    final neverAnswered =
        refused?.lastErrorCode == programDoorNotSavedCode &&
        selected != null &&
        selected.invited &&
        selected.rsvpStatus == ProgramRsvpStatus.pending &&
        selected.attendanceStatus == ProgramFunctionAttendanceStatus.expected &&
        view?.function.invitationMode ==
            ProgramFunctionInvitationMode.allGuests;
    final sheetError = neverAnswered
        ? l10n.hostStaffDoorNeverAnswered
        : failedHere
        ? operationsErrorMessage(operations)
        : refused == null
        ? null
        : appErrorMessage(
            ValidationException(
              'The door change was refused.',
              code: refused.doorRefusalCode,
            ),
            l10n: l10n,
          );
    final notices = operationsNotices(
      operations,
      savedAt: state.savedAt,
      errorInSheet: failedHere,
    );
    saving.settle(
      (id) => switch (state.guests
          .where((guest) => guest.guestId == id)
          .firstOrNull) {
        final guest? => _look(guest),
        null => null,
      },
    );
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
          saving: saving.ids,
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
            _failed = null;
          }),
          onCheckIn: (guest) => unawaited(_checkIn(operations, guest)),
          onRetry: () => ref.invalidate(
            programDoorViewStreamProvider(widget.programId, widget.functionId),
          ),
        ),
        overlay: _walkIn != null
            ? StaffWalkInSheet(
                key: ValueKey<String>(_walkIn!),
                saving: saving.ids.contains(_walkIn),
                error: sheetError,
                name: _walkInFor?.name ?? '',
                party: _walkInFor?.party ?? 1,
                onAdd: (name, party) =>
                    unawaited(_addWalkIn(operations, name, party)),
                onClose: () => setState(() => _walkIn = null),
              )
            : selected == null
            ? null
            : StaffDoorGuestSheet(
                key: ValueKey<String>(selected.guestId),
                guest: selected,
                saving: saving.ids.contains(selected.guestId),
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
                onWalkIn: !neverAnswered
                    ? null
                    : (party) => setState(() {
                        _failed = null;
                        _selected = null;
                        _walkIn = 'walk-in-${_walkIns++}';
                        _walkInFor = (
                          guestId: selected.guestId,
                          name: selected.displayName,
                          party: party,
                        );
                      }),
                onClose: () => setState(() => _selected = null),
              ),
        dock: state.doorOpen
            ? CatchDock(
                placement: CatchDockPlacement.bar,
                header: notices == null
                    ? null
                    : StaffOperationsNoticeList(notices),
                primary: CatchDockAction(
                  label: l10n.hostStaffDoorAddWalkIn,
                  icon: CatchIcons.addPerson,
                  onPressed: () => setState(() {
                    _failed = null;
                    _walkIn = 'walk-in-${_walkIns++}';
                    _walkInFor = null;
                  }),
                ),
              )
            : notices == null
            ? null
            : CatchDock.custom(child: StaffOperationsNoticeList(notices)),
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
  /// came, which is corrected first. For one who is in only that changes.
  Future<void> _checkIn(
    StaffOperations operations,
    ProgramDoorGuest guest, [
    int? party,
  ]) =>
      _run(operations, guest.guestId, before: _look(guest), (controller) async {
        Future<bool> record(String action, [int? partySize]) =>
            controller.doorAction(
              functionId: widget.functionId,
              guestId: guest.guestId,
              action: action,
              partySize: partySize,
            );
        final corrected = party != null && party != (guest.partySize ?? 1);
        // The server takes no new number for someone marked as not coming.
        if (guest.attendanceStatus == ProgramFunctionAttendanceStatus.noShow) {
          return await record('checkIn') &&
              (!corrected || await record('partySizeAdjust', party));
        }
        if (corrected && !await record('partySizeAdjust', party)) return false;
        return guest.isCheckedIn || await record('checkIn');
      });

  Future<void> _door(
    StaffOperations operations,
    ProgramDoorGuest guest,
    String action,
  ) => _run(
    operations,
    guest.guestId,
    before: _look(guest),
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
    final walkIn = _walkIn!;
    final standsFor = _walkInFor;
    final added = await _run(
      operations,
      walkIn,
      (controller) => controller.walkIn(
        functionId: widget.functionId,
        displayName: name,
        partySize: party,
      ),
    );
    // They are in now, so what was refused for them is settled.
    if (added && standsFor != null) {
      final controller = mounted
          ? operationsController(operations.accountId)
          : null;
      for (final refused in operations.outbox.refusedForDoorGuest(
        widget.functionId,
        standsFor.guestId,
      )) {
        await controller?.dismissReview(refused.clientOperationId);
      }
    }
    // With the sheet closed by hand the list stays as it is.
    if (added && mounted && _walkIn == walkIn) {
      setState(() {
        _walkIn = null;
        _filter = StaffDoorFilter.walkIns;
        _kept.clear();
      });
    }
  }

  /// Runs a door change for [id]; the guest's sheet closes once it is kept.
  Future<bool> _run(
    StaffOperations operations,
    String id,
    Future<bool> Function(ProgramOperationsController controller) command, {
    Object? before,
  }) async {
    if (_failed == id) setState(() => _failed = null);
    final done = await act(id, operations.accountId, command, before: before);
    if (!mounted) return done;
    setState(() {
      if (!done) _failed = id;
      if (done && _selected == id) _selected = null;
    });
    return done;
  }

  /// What a tap at the door changes about a guest.
  static Object _look(ProgramDoorGuest guest) =>
      (guest.attendanceStatus, guest.partySize);
}
