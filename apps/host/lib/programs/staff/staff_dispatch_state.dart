import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// One suggested car with its parties named from the roster and where it
/// stands.
@immutable
class StaffDispatchCarState {
  const StaffDispatchCarState({
    required this.group,
    required this.parties,
    this.stage = StaffDispatchCarStage.open,
    this.seats,
  });

  final TransportGroupSuggestion group;
  final List<StaffDispatchParty> parties;

  final StaffDispatchCarStage stage;
  final int? seats;
}

/// Where dispatch is: reading the plan, showing it, or unable to read it.
enum StaffDispatchStatus { loading, content, error }

/// The dispatcher's desk as plain values: the cars the plan suggests and
/// the parties it could not place.
@immutable
class StaffDispatchState {
  const StaffDispatchState({
    required this.status,
    this.cars = const <StaffDispatchCarState>[],
    this.toSend = 0,
    this.moved = false,
    this.unplaced = const <TransportUnassignedReason>[],
    this.savedAt,
  });

  const StaffDispatchState.loading()
    : this(status: StaffDispatchStatus.loading);

  /// Cars of the usual shape, drawn grey while the real ones load.
  static final sample = StaffDispatchState(
    status: StaffDispatchStatus.content,
    cars: [_sampleCar('1'), _sampleCar('2')],
    toSend: 2,
  );

  const StaffDispatchState.error() : this(status: StaffDispatchStatus.error);

  /// Names each suggestion's parties from [roster] (when it has loaded) and
  /// marks the cars [outbox] already holds a dispatch for. A car that [kept]
  /// already showed stays in its place; [sent] are the ones sent from here.
  factory StaffDispatchState.fromPlan(
    ProgramTransportPlan plan, {
    required ProgramOperationOutboxSummary outbox,
    required List<ProgramVehicleClass> vehicleClasses,
    ProgramArrivalsRoster? roster,
    StaffKeptRows<TransportGroupSuggestion>? kept,
    Set<String> sent = const {},
    DateTime? savedAt,
  }) {
    final rows = {
      for (final row in roster?.rows ?? const <ArrivalsRosterRow>[])
        row.legId: row,
    };
    final queued = _legsIn(outbox, ProgramOperationOutboxStatus.pending);
    final refused = staffRefusedLegs(outbox);
    final seats = {
      for (final vehicle in vehicleClasses)
        vehicle.id: vehicle.passengerCapacity,
    };
    final now = {
      for (final group in plan.groups) group.legIds.join('-'): group,
    };
    kept?.show(now);
    final shown = {...?kept?.places, ...now};
    return StaffDispatchState(
      status: StaffDispatchStatus.content,
      cars: [
        for (final MapEntry(key: id, value: group) in shown.entries)
          StaffDispatchCarState(
            group: group,
            seats: seats[group.vehicleClassId],
            stage: group.legIds.any(refused.contains)
                ? StaffDispatchCarStage.refused
                : group.legIds.any(queued.contains)
                ? StaffDispatchCarStage.saved
                : sent.contains(id)
                ? StaffDispatchCarStage.sent
                : now.containsKey(id)
                ? StaffDispatchCarStage.open
                : StaffDispatchCarStage.changed,
            parties: [
              for (final legId in group.legIds)
                if (rows[legId] case final row?)
                  StaffDispatchParty(
                    title: row.partyTitle,
                    passengers: row.passengers,
                    ready: row.readiness == TravelLegReadiness.ready,
                  ),
            ],
          ),
      ],
      toSend: [
        for (final MapEntry(key: id, value: group) in now.entries)
          if (!sent.contains(id) && !group.legIds.any(queued.contains)) id,
      ].length,
      moved: !listEquals([...shown.keys], [...now.keys]),
      unplaced: [for (final item in plan.unassigned) item.reason],
      savedAt: savedAt,
    );
  }

  final StaffDispatchStatus status;
  final List<StaffDispatchCarState> cars;

  /// How many cars the plan has still to send.
  final int toSend;

  /// A car has gone, or others have come between, since the page drew them.
  final bool moved;

  /// Why each party the plan could not place was left out.
  final List<TransportUnassignedReason> unplaced;

  /// When this phone saved the plan it shows, while offline.
  final DateTime? savedAt;
}

/// The parties of the cars the server refused, until someone looks at them.
Set<String> staffRefusedLegs(ProgramOperationOutboxSummary outbox) =>
    _legsIn(outbox, ProgramOperationOutboxStatus.needsReview);

Set<String> _legsIn(
  ProgramOperationOutboxSummary outbox,
  ProgramOperationOutboxStatus status,
) => {
  for (final entry in outbox.entries)
    if (entry.kind == ProgramOperationKind.dispatch && entry.status == status)
      ...(entry.payload['legIds']! as List).cast<String>(),
};

const _sampleParty = StaffDispatchParty(
  title: CatchSkeleton.samplePersonName,
  passengers: 2,
  ready: true,
);

// Each car needs its own id: the page builds its keys from them.
StaffDispatchCarState _sampleCar(String id) => StaffDispatchCarState(
  group: TransportGroupSuggestion(
    legIds: ['loading-$id'],
    partyIds: const [],
    destinationHotelId: null,
    destinationLabel: CatchSkeleton.sampleLocationText,
    readiness: TransportGroupReadiness.ready,
    vehicleClassId: 'loading',
    vehicleClassLabel: CatchSkeleton.sampleRecordTitle,
    passengers: 4,
    luggageUnits: 0,
    earliestCurbAt: DateTime(2026),
    latestCurbAt: DateTime(2026),
    dispatchBy: null,
    waitOverdue: false,
  ),
  seats: 6,
  parties: const [_sampleParty, _sampleParty],
);
