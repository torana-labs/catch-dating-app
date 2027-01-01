import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operation_projection.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// One party as the greeter sees it, with this phone's unsent change folded
/// in.
@immutable
class StaffArrival {
  const StaffArrival({
    required this.row,
    required this.blocked,
    required this.place,
    this.queued,
  });

  final ArrivalsRosterRow row;

  /// The list the party belongs in now; null once it has left.
  final StaffArrivalPlace? place;

  /// A refused change or a dispatch holds the party; no new move.
  final bool blocked;

  /// The latest change this phone holds for the party.
  final ProgramOperationOutboxStatus? queued;
}

/// The greeter's lists: parties that need someone, those at the curb, and those
/// still to land.
enum StaffArrivalPlace { needsYou, atCurb, landing }

/// Where the arrivals roster is: reading, showing, or unable to read.
enum StaffArrivalsStatus { loading, content, error }

/// The greeter's roster as plain values: every party in its list, by curb
/// time, and the counts above.
@immutable
class StaffArrivalsState {
  const StaffArrivalsState({
    required this.status,
    this.arrivals = const <StaffArrival>[],
    this._kept,
    this.waiting = 0,
    this.generatedAt,
    this.savedAt,
  });

  const StaffArrivalsState.loading()
    : this(status: StaffArrivalsStatus.loading);

  const StaffArrivalsState.error() : this(status: StaffArrivalsStatus.error);

  /// A curb of the usual shape, drawn grey while the real one loads.
  static final sample = StaffArrivalsState(
    status: StaffArrivalsStatus.content,
    arrivals: [for (var index = 1; index <= 4; index++) _sampleArrival(index)],
  );

  /// Sorts [roster] with [outbox] folded in: every saved change shows as
  /// the party's state until the server answers. A party that [kept] already
  /// showed stays in its list and its place there.
  factory StaffArrivalsState.fromRoster(
    ProgramArrivalsRoster roster, {
    required ProgramOperationOutboxSummary outbox,
    StaffKeptRows<StaffArrivalPlace>? kept,
    DateTime? savedAt,
  }) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final arrivals = [
      for (final source in roster.rows)
        if (projectProgramArrival(source, outbox) case final projection)
          StaffArrival(
            row: projection.row,
            blocked: projection.blocked,
            queued: outbox.forLeg(source.legId)?.status,
            place: projection.row.needsAttention
                ? StaffArrivalPlace.needsYou
                : switch (projection.row.readiness) {
                    TravelLegReadiness.ready => StaffArrivalPlace.atCurb,
                    TravelLegReadiness.expected => StaffArrivalPlace.landing,
                    _ => null,
                  },
          ),
    ]..sort((a, b) => (a.row.curbAt ?? epoch).compareTo(b.row.curbAt ?? epoch));
    final places = {
      for (final arrival in arrivals) arrival.row.legId: ?arrival.place,
    };
    kept?.show(places, join: kept.places.isEmpty);
    final shown = kept?.places.keys.toSet() ?? places.keys.toSet();
    return StaffArrivalsState(
      status: StaffArrivalsStatus.content,
      arrivals: arrivals,
      kept: kept?.places,
      waiting: places.keys.where((id) => !shown.contains(id)).length,
      generatedAt: roster.generatedAt,
      savedAt: savedAt,
    );
  }

  final StaffArrivalsStatus status;

  /// Every party, by curb time.
  final List<StaffArrival> arrivals;

  /// The list each party was first shown in, in that order.
  final Map<String, StaffArrivalPlace>? _kept;

  /// How many parties have joined since the page drew its lists.
  final int waiting;

  /// When the server built the roster.
  final DateTime? generatedAt;

  /// When this phone saved the roster it shows, while offline.
  final DateTime? savedAt;

  List<StaffArrival> _now(StaffArrivalPlace place) => [
    for (final arrival in arrivals)
      if (arrival.place == place) arrival,
  ];

  /// The parties the page shows under [place].
  List<StaffArrival> shownIn(StaffArrivalPlace place) {
    final kept = _kept;
    if (kept == null) return _now(place);
    final byId = {for (final arrival in arrivals) arrival.row.legId: arrival};
    return [
      for (final MapEntry(:key, :value) in kept.entries)
        if (value == place) ?byId[key],
    ];
  }

  /// A party has moved on from where the page still shows it.
  bool get moved => StaffArrivalPlace.values.any(
    (place) => !listEquals(
      [for (final arrival in shownIn(place)) arrival.row.legId],
      [for (final arrival in _now(place)) arrival.row.legId],
    ),
  );

  /// Nobody is out, landing or in need of someone.
  bool get nobodyDue =>
      StaffArrivalPlace.values.every((place) => shownIn(place).isEmpty);

  /// Parties out at the curb.
  int get curbParties => _now(StaffArrivalPlace.atCurb).length;

  static int _people(Iterable<StaffArrival> arrivals) =>
      arrivals.fold(0, (sum, arrival) => sum + arrival.row.passengers);

  /// People out at the curb.
  int get curbPeople => _people(_now(StaffArrivalPlace.atCurb));

  /// People still to land.
  int get landingPeople => _people(_now(StaffArrivalPlace.landing));

  /// People already sent on to their hotels.
  int get sent => _people(
    arrivals.where(
      (arrival) =>
          arrival.row.readiness == TravelLegReadiness.dispatched ||
          arrival.row.readiness == TravelLegReadiness.arrived,
    ),
  );
}

// Each row needs its own id: the page builds its keys from them.
StaffArrival _sampleArrival(int index) => StaffArrival(
  row: ArrivalsRosterRow(
    legId: 'loading-$index',
    guestId: 'loading',
    partyId: null,
    guestDisplayName: CatchSkeleton.samplePersonName,
    partyLabel: null,
    partyGuestIds: const [],
    passengers: 2,
    luggageUnits: 0,
    flightNumber: null,
    originIata: null,
    arrivalTerminal: null,
    flightStatus: TravelLegFlightStatus.scheduled,
    curbAt: null,
    curbSource: null,
    unavailableReason: null,
    readiness: index.isEven
        ? TravelLegReadiness.ready
        : TravelLegReadiness.expected,
    claimedByDisplay: null,
    claimedByMe: false,
    destinationHotelId: null,
    destinationLabel: CatchSkeleton.sampleLocationText,
    requiredCapabilities: const {},
    dedicatedVehicle: false,
    revision: 0,
  ),
  blocked: false,
  place: index.isEven ? StaffArrivalPlace.atCurb : StaffArrivalPlace.landing,
);
