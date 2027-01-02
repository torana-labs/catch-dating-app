import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// Where the hotel desk is: reading, showing, or unable to read.
enum StaffHotelDeskStatus { loading, content, error }

/// The hotel desk as plain values: cars on the way, guests at the desk
/// waiting for keys, parties still at the airport, and the counts above.
@immutable
class StaffHotelDeskState {
  const StaffHotelDeskState({
    required this.status,
    this.hotelName,
    this.cars = const <ProgramTripSummary>[],
    this.carsOnTheWay = const <String>{},
    this.atDesk = const <ProgramStay>[],
    this.stillToLeave = const <HotelExpectedLeg>[],
    this.rooms,
    this.checkedIn,
    this.roomsFree,
    this.generatedAt,
    this.moreCars = false,
    this.moreExpected = false,
    this.stillToCome = 0,
    this.carsMoved = false,
    this.newCars = 0,
    this.guestsWaiting = const <String>{},
    this.guestsMoved = false,
    this.newGuests = 0,
  });

  const StaffHotelDeskState.loading()
    : this(status: StaffHotelDeskStatus.loading);

  /// A desk of the usual shape, drawn grey while the real one loads.
  static final sample = StaffHotelDeskState(
    status: StaffHotelDeskStatus.content,
    atDesk: [_sampleStay(1), _sampleStay(2)],
    stillToLeave: [_sampleLeg(1), _sampleLeg(2)],
    checkedIn: 10,
    roomsFree: 10,
    stillToCome: 10,
  );

  const StaffHotelDeskState.error() : this(status: StaffHotelDeskStatus.error);

  /// The inbound board, with the room board when it has loaded for the
  /// keys, the room numbers and the check-in and free-room counts. Both
  /// lists are live and whole; the desk shows [carsShown] cars and
  /// [expectedShown] parties and offers the rest on More, while the counts
  /// cover every row. Cars and guests in [keptCars] and [keptGuests] stay
  /// where they are, and new ones wait until the desk asks for them.
  factory StaffHotelDeskState.fromInbound(
    ProgramHotelInbound inbound, {
    ProgramHotelRooms? rooms,
    int carsShown = 1 << 30,
    int expectedShown = 1 << 30,
    StaffKeptRows<ProgramTripSummary>? keptCars,
    StaffKeptRows<ProgramStay>? keptGuests,
  }) {
    final cars = {
      for (final trip in inbound.trips)
        if (trip.status == TransportTripStatus.enRoute) trip.tripId: trip,
    };
    final stays = rooms?.stays ?? const <ProgramStay>[];
    final guests = {
      for (final stay in stays)
        if (stay.hotelArrivedAt != null &&
            (stay.status == ProgramStayStatus.held ||
                stay.status == ProgramStayStatus.confirmed))
          stay.stayId: stay,
    };
    keptCars?.show(cars, join: false);
    if (rooms != null) keptGuests?.show(guests, join: false);
    final trips = {for (final trip in inbound.trips) trip.tripId: trip};
    final byStay = {for (final stay in stays) stay.stayId: stay};
    final shownCars = [
      for (final MapEntry(:key, :value) in (keptCars?.places ?? cars).entries)
        trips[key] ?? value,
    ];
    final shownGuests = [
      for (final MapEntry(:key, :value)
          in (keptGuests?.places ?? guests).entries)
        byStay[key] ?? value,
    ];
    final carIds = {for (final trip in shownCars) trip.tripId};
    final guestIds = {for (final stay in shownGuests) stay.stayId};
    return StaffHotelDeskState(
      status: StaffHotelDeskStatus.content,
      hotelName: inbound.hotelName,
      cars: shownCars.take(carsShown).toList(growable: false),
      carsOnTheWay: cars.keys.toSet(),
      atDesk: shownGuests,
      stillToLeave: inbound.expectedLegs
          .take(expectedShown)
          .toList(growable: false),
      rooms: rooms == null ? null : _roomsByName(stays),
      checkedIn: rooms == null
          ? null
          : stays
                .where((stay) => stay.status == ProgramStayStatus.checkedIn)
                .length,
      roomsFree: rooms?.roomBlocks.fold<int>(
        0,
        (sum, block) => sum + block.remainingRooms,
      ),
      generatedAt: inbound.generatedAt,
      moreCars: shownCars.length > carsShown,
      moreExpected: inbound.expectedLegs.length > expectedShown,
      carsMoved: !setEquals(carIds, cars.keys.toSet()),
      newCars: cars.keys.toSet().difference(carIds).length,
      guestsWaiting: guests.keys.toSet(),
      guestsMoved: !setEquals(guestIds, guests.keys.toSet()),
      newGuests: guests.keys.toSet().difference(guestIds).length,
      stillToCome:
          cars.values.fold(0, (sum, trip) => sum + trip.passengerCount) +
          inbound.expectedLegs.fold(0, (sum, leg) => sum + leg.passengers),
    );
  }

  final StaffHotelDeskStatus status;
  final String? hotelName;

  /// The cars the desk shows, the ones that just came included.
  final List<ProgramTripSummary> cars;

  /// Every car still on its way, by trip.
  final Set<String> carsOnTheWay;

  /// The guests the desk shows, the ones who just got their keys included.
  final List<ProgramStay> atDesk;
  final List<HotelExpectedLeg> stillToLeave;

  /// Room labels by guest name, for a car's passengers, who come as names
  /// only: two guests of one name show both rooms, never just one of them.
  /// Null until the room board has loaded.
  final Map<String, String>? rooms;

  /// Guests checked in, once the room board has loaded.
  final int? checkedIn;

  /// Rooms still free across the hotel's blocks, once the room board has
  /// loaded.
  final int? roomsFree;
  final DateTime? generatedAt;

  /// More cars or expected parties than the desk shows so far.
  final bool moreCars;
  final bool moreExpected;

  /// Cars have come or gone since the desk drew them, and how many it doesn't
  /// show yet.
  final bool carsMoved;
  final int newCars;

  /// Every guest still waiting for keys, by stay.
  final Set<String> guestsWaiting;

  /// Guests have come or gone since the desk drew them, and how many it
  /// doesn't show yet.
  final bool guestsMoved;
  final int newGuests;

  /// People in cars on the way and still at the airport, over every row.
  final int stillToCome;
}

Map<String, String> _roomsByName(List<ProgramStay> stays) {
  final labels = <String, Set<String>>{};
  for (final stay in stays) {
    final room = stay.roomLabel;
    if (room == null ||
        stay.status == ProgramStayStatus.cancelled ||
        stay.status == ProgramStayStatus.checkedOut) {
      continue;
    }
    labels.putIfAbsent(stay.guestDisplayName, () => {}).add(room);
  }
  return {
    for (final MapEntry(:key, :value) in labels.entries) key: value.join(' / '),
  };
}

// Each row needs its own id: the page builds its keys from them.
ProgramStay _sampleStay(int index) => ProgramStay(
  stayId: 'loading-$index',
  guestId: 'loading',
  guestDisplayName: CatchSkeleton.samplePersonName,
  roomBlockId: null,
  roomLabel: '100',
  status: ProgramStayStatus.held,
  startsAt: null,
  endsAt: null,
  roomReadyAt: null,
  hotelArrivedAt: null,
  revision: 0,
);

HotelExpectedLeg _sampleLeg(int index) => HotelExpectedLeg(
  legId: 'loading-$index',
  guestDisplayName: CatchSkeleton.samplePersonName,
  partyLabel: null,
  passengers: 2,
  curbAt: null,
  readiness: TravelLegReadiness.expected,
);
