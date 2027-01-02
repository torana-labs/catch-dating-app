import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// The list a journey or a link was changed from.
enum HostProgramTravelPart { needsYou, arrivals, departures, vendors }

/// Why the last change from one list was not saved.
typedef HostProgramTravelFailure = ({
  HostProgramTravelPart part,
  String message,
});

/// One day of arrivals: the day and how many people land.
typedef HostProgramArrivalDay = ({DateTime day, int people});

/// One day of departures; [day] is null for those with no time yet.
typedef HostProgramDepartureDay = ({DateTime? day, int people});

/// Travel for the planner: the program (pickup points and hotels), the
/// arrivals roster (`getProgramArrivalsRoster`), the suggested cars
/// (`getProgramTransportPlan`) and the trips so far (`listProgramTrips`),
/// all callables across every pickup point.
@immutable
class HostProgramTravelState {
  const HostProgramTravelState({
    required this.program,
    this.roster,
    this.plan,
    this.trips,
    this.vendors,
    this.vendorsError,
    this.planError,
    this.departures,
    this.departuresError,
    this.error,
    this.failure,
  });

  final HostProgramState program;

  /// Null while it loads or when it failed.
  final ProgramArrivalsRoster? roster;
  final ProgramTransportPlan? plan;
  final ProgramTripList? trips;

  /// The car companies on this program; null while they load or when that
  /// failed.
  final List<ProgramVendorOption>? vendors;

  /// Why the car companies could not be read; [vendors] is null then.
  final Object? vendorsError;

  /// Why the suggested cars could not be worked out; [plan] is null then.
  final Object? planError;

  /// Everyone leaving, from every hotel; null while any hotel loads or when
  /// one failed, so a part is never shown as the whole.
  final List<ProgramDepartureRow>? departures;

  /// Why the departures could not be read; [departures] is null then.
  final Object? departuresError;

  /// The first travel read that failed.
  final Object? error;

  /// It stays until the next try.
  final HostProgramTravelFailure? failure;

  List<ProgramHotel> get hotels => program.detail?.hotels ?? const [];
  List<ProgramStation> get pickupPoints =>
      program.detail?.pickupPoints ?? const [];

  HostProgramStatus get status {
    if (program.status != HostProgramStatus.ready) return program.status;
    if (roster == null && error != null) return HostProgramStatus.error;
    if (roster == null) return HostProgramStatus.loading;
    return HostProgramStatus.ready;
  }

  List<ArrivalsRosterRow> get rows => roster?.rows ?? const [];

  int _people(Iterable<ArrivalsRosterRow> rows) =>
      rows.fold(0, (sum, row) => sum + row.passengers);

  /// Everyone on an inbound leg.
  int get flyingIn => _people(rows);

  /// People whose flight number is in.
  int get withFlight => _people(rows.where((row) => row.flightNumber != null));

  /// People whose arrival is not known yet: no flight or landing time on their
  /// journey, or no journey at all, except those who are not coming and those
  /// their household's journey already has a seat for. Null
  /// until the guests are read, because the count would be too low.
  int? get missing {
    if (program.guests == null) return null;
    return _people(
          rows.where(
            (row) =>
                row.flightNumber == null ||
                row.unavailableReason == TimingUnavailableReason.missingTiming,
          ),
        ) +
        _withNoJourney;
  }

  int get _withNoJourney {
    final households = {
      for (final guest in program.guests!.guests)
        guest.guestId: guest.householdId,
    };
    // One arrival added for a family of four brings three more of them.
    final seats = <String, int>{};
    for (final row in rows) {
      if (households[row.guestId] case final household?) {
        seats[household] = (seats[household] ?? 0) + row.passengers - 1;
      }
    }
    var count = 0;
    for (final guest in guestsWithoutArrival) {
      if (guest.rsvpStatus == 'declined') continue;
      final free = seats[guest.householdId] ?? 0;
      if (free > 0) {
        seats[guest.householdId!] = free - 1;
      } else {
        count++;
      }
    }
    return count;
  }

  /// Legs that were diverted, cancelled or are missing a time.
  List<ArrivalsRosterRow> get needsYou =>
      rows.where((row) => row.needsAttention).toList();

  /// Guests with no way in yet, by name.
  List<ProgramGuestRow> get guestsWithoutArrival {
    return _guestsExcept({
      for (final row in rows) ...{row.guestId, ...row.partyGuestIds},
    });
  }

  /// Guests with no way home yet, by name.
  List<ProgramGuestRow> get guestsWithoutDeparture => _guestsExcept({
    for (final row in departures ?? const <ProgramDepartureRow>[]) row.guestId,
  });

  List<ProgramGuestRow> _guestsExcept(Set<String> guestIds) =>
      [
        for (final guest in program.guests?.guests ?? const <ProgramGuestRow>[])
          if (!guestIds.contains(guest.guestId)) guest,
      ]..sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );

  /// Who has to leave their hotel on [day], in that order; null is everyone
  /// with no time yet.
  List<ProgramDepartureRow> departuresOn(DateTime? day) =>
      [
        for (final row in departures ?? const <ProgramDepartureRow>[])
          if (_dayOf(row.leaveBy) == day) row,
      ]..sort(
        (a, b) => day == null
            ? a.guestDisplayName.toLowerCase().compareTo(
                b.guestDisplayName.toLowerCase(),
              )
            : a.leaveBy!.compareTo(b.leaveBy!),
      );

  static DateTime? _dayOf(DateTime? at) =>
      at == null ? null : DateTime(at.year, at.month, at.day);

  /// People leaving per day, in day order, then those with no time yet.
  List<HostProgramDepartureDay> get departureDays {
    final byDay = <DateTime?, int>{};
    for (final row in departures ?? const <ProgramDepartureRow>[]) {
      final day = _dayOf(row.leaveBy);
      byDay[day] = (byDay[day] ?? 0) + row.passengers;
    }
    final days = byDay.keys.nonNulls.toList()..sort();
    return [
      for (final day in days) (day: day, people: byDay[day]!),
      if (byDay[null] case final people?) (day: null, people: people),
    ];
  }

  /// Who reaches the curb on [day], in that order.
  List<ArrivalsRosterRow> arrivalsOn(DateTime day) => [
    for (final row in rows)
      if (row.curbAt case final at?
          when at.year == day.year &&
              at.month == day.month &&
              at.day == day.day)
        row,
  ]..sort((a, b) => a.curbAt!.compareTo(b.curbAt!));

  /// People landing per day, in day order.
  List<HostProgramArrivalDay> get days {
    final byDay = <DateTime, int>{};
    for (final row in rows) {
      final at = row.curbAt;
      if (at == null) continue;
      final day = DateTime(at.year, at.month, at.day);
      byDay[day] = (byDay[day] ?? 0) + row.passengers;
    }
    final days = byDay.keys.toList()..sort();
    return [for (final day in days) (day: day, people: byDay[day]!)];
  }

  /// The day the most people land.
  HostProgramArrivalDay? get busiest {
    HostProgramArrivalDay? best;
    for (final day in days) {
      if (best == null || day.people > best.people) best = day;
    }
    return best;
  }

  /// People landing on [day] in six two-hour windows from 8 AM (earlier
  /// landings count in the first, later ones in the last), as (window
  /// start hour, people). Those before the first landing and after the last
  /// are left out.
  List<(int, int)> windows(DateTime day) {
    final counts = <int, int>{
      for (var hour = 8; hour <= 18; hour += 2) hour: 0,
    };
    for (final row in rows) {
      final at = row.curbAt;
      if (at == null ||
          at.year != day.year ||
          at.month != day.month ||
          at.day != day.day) {
        continue;
      }
      final hour = (at.hour.clamp(8, 19) ~/ 2) * 2;
      counts[hour] = (counts[hour] ?? 0) + row.passengers;
    }
    final busy = [
      for (final MapEntry(:key, :value) in counts.entries)
        if (value > 0) key,
    ];
    return [
      for (final MapEntry(:key, :value) in counts.entries)
        if (busy.isNotEmpty && key >= busy.first && key <= busy.last)
          (key, value),
    ];
  }
}

/// The shape of Travel while it loads, never shown as text.
final hostProgramTravelSample = HostProgramTravelState(
  program: const HostProgramState.loading(),
  roster: ProgramArrivalsRoster(
    programId: '',
    accessExpiresAt: null,
    pickupPointId: null,
    generatedAt: DateTime(2026),
    vehicleClasses: const [],
    rows: [
      // Three times on the first day, which the chart sets side by side.
      for (final (row, (day, hour)) in const [
        (1, 10),
        (1, 12),
        (1, 14),
        (2, 12),
        (3, 12),
      ].indexed)
        ArrivalsRosterRow(
          legId: '$row',
          guestId: '$row',
          partyId: null,
          guestDisplayName: CatchSkeleton.samplePersonName,
          partyLabel: null,
          partyGuestIds: const [],
          passengers: 20,
          luggageUnits: 0,
          flightNumber: '',
          originIata: null,
          arrivalTerminal: null,
          flightStatus: TravelLegFlightStatus.scheduled,
          curbAt: DateTime(2026, 1, day, hour),
          curbSource: null,
          unavailableReason: null,
          readiness: TravelLegReadiness.expected,
          claimedByDisplay: null,
          claimedByMe: false,
          destinationHotelId: null,
          destinationLabel: CatchSkeleton.sampleLocationText,
          requiredCapabilities: const {},
          dedicatedVehicle: false,
          revision: 0,
        ),
    ],
  ),
);
