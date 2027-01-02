import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// Which guests a function's door shows: still expected, in, or walk-ins.
enum StaffDoorFilter { expected, checkedIn, walkIns }

/// Where the door is: reading the roster, showing it, or unable to read it.
enum StaffDoorStatus { loading, content, error }

/// A walk-in this phone registered that the server has not answered yet.
@immutable
class StaffPendingWalkIn {
  const StaffPendingWalkIn({
    required this.operationId,
    required this.name,
    required this.status,
    this.partySize = 1,
  });

  final String operationId;
  final String name;
  final int partySize;
  final ProgramOperationOutboxStatus status;
}

/// Everything a function's door shows, as plain values.
@immutable
class StaffDoorState {
  const StaffDoorState({
    required this.status,
    this.view,
    this.guests = const [],
    this.outbox = const ProgramOperationOutboxSummary([]),
    this.filter = StaffDoorFilter.expected,
    this.query = '',
    this.selectedGuestId,
    this.savedAt,
    this._kept,
  });

  const StaffDoorState.loading() : this(status: StaffDoorStatus.loading);

  const StaffDoorState.error() : this(status: StaffDoorStatus.error);

  /// The door of [view] with [outbox] folded in: a guest this phone checked in
  /// is in, sent or not. A row that [kept] already showed stays where it is.
  factory StaffDoorState.fromView(
    ProgramDoorView view, {
    required ProgramOperationOutboxSummary outbox,
    StaffDoorFilter filter = StaffDoorFilter.expected,
    String query = '',
    String? selectedGuestId,
    StaffKeptRows<StaffDoorFilter>? kept,
    DateTime? savedAt,
  }) {
    StaffDoorState state([Map<String, StaffDoorFilter>? places]) =>
        StaffDoorState(
          status: StaffDoorStatus.content,
          view: view,
          guests: [
            for (final guest in view.guests)
              _asSaved(guest, outbox, view.functionId),
          ],
          outbox: outbox,
          filter: filter,
          query: query,
          selectedGuestId: selectedGuestId,
          savedAt: savedAt,
          kept: places,
        );
    if (kept == null) return state();
    kept.show({for (final guest in state()._now) guest.guestId: filter});
    return state(kept.places);
  }

  /// A door of the usual shape, drawn grey while the real one loads.
  static final sample = StaffDoorState(
    status: StaffDoorStatus.content,
    view: _sampleView,
    guests: _sampleView.guests,
  );

  final StaffDoorStatus status;

  /// The function's door roster, once it has loaded.
  final ProgramDoorView? view;

  /// The roster's guests as this phone knows them.
  final List<ProgramDoorGuest> guests;

  /// The door changes this phone holds.
  final ProgramOperationOutboxSummary outbox;
  final StaffDoorFilter filter;

  /// The search over the loaded guests.
  final String query;

  /// The guest whose sheet is open.
  final String? selectedGuestId;

  /// When this phone saved the roster it shows, while offline.
  final DateTime? savedAt;

  /// The rows shown since the list was last asked for.
  final Map<String, StaffDoorFilter>? _kept;

  ProgramDoorGuest? get selected =>
      guests.where((guest) => guest.guestId == selectedGuestId).firstOrNull;

  bool _matches(ProgramDoorGuest guest) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return true;
    return guest.displayName.toLowerCase().contains(term) ||
        (guest.householdLabel?.toLowerCase().contains(term) ?? false);
  }

  bool _isUnder(ProgramDoorGuest guest, StaffDoorFilter filter) =>
      switch (filter) {
        StaffDoorFilter.expected =>
          guest.invited &&
              guest.attendanceStatus !=
                  ProgramFunctionAttendanceStatus.checkedIn,
        StaffDoorFilter.checkedIn =>
          guest.attendanceStatus == ProgramFunctionAttendanceStatus.checkedIn,
        StaffDoorFilter.walkIns => !guest.invited,
      };

  List<ProgramDoorGuest> get _now => [
    for (final guest in guests)
      if (_isUnder(guest, filter) && _matches(guest)) guest,
  ];

  /// The guests the page shows under [filter] that match [query].
  List<ProgramDoorGuest> get shown {
    final kept = _kept;
    if (kept == null) return _now;
    final byId = {for (final guest in guests) guest.guestId: guest};
    return [for (final id in kept.keys) ?byId[id]];
  }

  /// Someone has come or gone since the page drew the list.
  bool get moved => !listEquals(
    [for (final guest in shown) guest.guestId],
    [for (final guest in _now) guest.guestId],
  );

  static int _heads(Iterable<ProgramDoorGuest> guests) =>
      guests.fold(0, (sum, guest) => sum + (guest.partySize ?? 1));

  /// Walk-ins this phone registered and has not sent yet.
  List<StaffPendingWalkIn> get pendingWalkIns => [
    if (view case final view?)
      for (final entry in outbox.walkInsFor(view.functionId))
        StaffPendingWalkIn(
          operationId: entry.clientOperationId,
          name: entry.payload['displayName']! as String,
          partySize: entry.payload['partySize'] as int? ?? 1,
          status: entry.status,
        ),
  ];

  /// How many people are under [filter], whatever the search. Expected counts
  /// who said yes, as the function's other pages do, though the list shows
  /// everyone invited.
  int headsUnder(StaffDoorFilter filter) =>
      _heads([
        for (final guest in guests)
          if (_isUnder(guest, filter) &&
              (filter != StaffDoorFilter.expected ||
                  guest.rsvpStatus == ProgramRsvpStatus.attending &&
                      guest.attendanceStatus !=
                          ProgramFunctionAttendanceStatus.noShow))
            guest,
      ]) +
      (filter == StaffDoorFilter.walkIns
          ? pendingWalkIns
                .where(
                  (walkIn) =>
                      walkIn.status != ProgramOperationOutboxStatus.needsReview,
                )
                .fold(0, (sum, walkIn) => sum + walkIn.partySize)
          : 0);

  /// Nobody is on the list, and nobody walked in.
  bool get nobody => guests.isEmpty && pendingWalkIns.isEmpty;

  /// The latest door change this phone holds for [guest].
  ProgramOperationOutboxStatus? queuedFor(ProgramDoorGuest guest) =>
      view == null
      ? null
      : outbox.forDoorGuest(view!.functionId, guest.guestId)?.status;

  /// Check-ins that were refused for guests who are in all the same, such as
  /// by a colleague before the door closed. Nothing is left to do about them.
  List<({String guestId, String operationId})> get settledCheckIns => [
    for (final guest in view?.guests ?? const <ProgramDoorGuest>[])
      if (guest.isCheckedIn)
        for (final refused in outbox.refusedForDoorGuest(
          view!.functionId,
          guest.guestId,
        ))
          if (refused.payload['action'] == 'checkIn')
            (guestId: guest.guestId, operationId: refused.clientOperationId),
  ];

  /// The function takes check-ins now.
  bool get doorOpen =>
      view != null &&
      view!.function.checkInEnabled &&
      view!.function.status == ProgramFunctionStatus.scheduled;
}

/// [guest] with every change of theirs that waits on this phone.
ProgramDoorGuest _asSaved(
  ProgramDoorGuest guest,
  ProgramOperationOutboxSummary outbox,
  String functionId,
) {
  var saved = guest;
  for (final entry in outbox.entries) {
    if (entry.status == ProgramOperationOutboxStatus.needsReview ||
        !entry.affectsDoorGuest(functionId, guest.guestId)) {
      continue;
    }
    saved = saved.at(switch (entry.payload['action']) {
      'checkIn' => ProgramFunctionAttendanceStatus.checkedIn,
      'undoCheckIn' => ProgramFunctionAttendanceStatus.expected,
      'markNoShow' => ProgramFunctionAttendanceStatus.noShow,
      _ => saved.attendanceStatus,
    }, partySize: entry.payload['partySize'] as int?);
  }
  return saved;
}

final _sampleView = ProgramDoorView(
  programId: 'loading',
  functionId: 'loading',
  serverTime: DateTime(2026),
  accessExpiresAt: null,
  function: ProgramDoorFunction(
    name: CatchSkeleton.sampleRecordTitle,
    invitationMode: ProgramFunctionInvitationMode.values.first,
    status: ProgramFunctionStatus.scheduled,
    checkInEnabled: true,
    startsAt: DateTime(2026),
    endsAt: DateTime(2026),
    expectedCount: 100,
    checkedInCount: 10,
  ),
  counts: const ProgramDoorCounts(
    listedCount: 100,
    expectedHeads: 100,
    checkedInHeads: 10,
    checkedInParties: 10,
    noShowCount: 0,
    walkInCount: 1,
  ),
  guests: [
    // Each row needs its own id: the page builds its keys from them.
    for (var index = 0; index < 5; index++)
      ProgramDoorGuest(
        guestId: 'loading-$index',
        displayName: CatchSkeleton.samplePersonName,
        invited: true,
        rsvpStatus: ProgramRsvpStatus.attending,
        attendanceStatus: ProgramFunctionAttendanceStatus.expected,
        partySize: 2,
      ),
  ],
  journal: const [],
);
