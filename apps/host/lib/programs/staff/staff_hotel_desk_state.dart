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
    this.onTheWay = const <ProgramTripSummary>[],
    this.atDesk = const <ProgramStay>[],
    this.stillToLeave = const <HotelExpectedLeg>[],
    this.rooms = const <String, String>{},
    this.checkedIn,
    this.roomsFree,
    this.generatedAt,
    this.moreCars = false,
    this.moreExpected = false,
    this.paged = false,
    this.stillToCome = 0,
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
  /// cover every row.
  factory StaffHotelDeskState.fromInbound(
    ProgramHotelInbound inbound, {
    ProgramHotelRooms? rooms,
    int carsShown = 1 << 30,
    int expectedShown = 1 << 30,
    bool paged = false,
  }) {
    final cars = [
      for (final trip in inbound.trips)
        if (trip.status == TransportTripStatus.enRoute) trip,
    ];
    final stays = rooms?.stays ?? const <ProgramStay>[];
    return StaffHotelDeskState(
      status: StaffHotelDeskStatus.content,
      hotelName: inbound.hotelName,
      onTheWay: cars.take(carsShown).toList(growable: false),
      atDesk: [
        for (final stay in stays)
          if (stay.hotelArrivedAt != null &&
              (stay.status == ProgramStayStatus.held ||
                  stay.status == ProgramStayStatus.confirmed))
            stay,
      ],
      stillToLeave: inbound.expectedLegs
          .take(expectedShown)
          .toList(growable: false),
      rooms: {for (final stay in stays) stay.guestDisplayName: ?stay.roomLabel},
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
      moreCars: cars.length > carsShown,
      moreExpected: inbound.expectedLegs.length > expectedShown,
      paged: paged,
      stillToCome:
          cars.fold(0, (sum, trip) => sum + trip.passengerCount) +
          inbound.expectedLegs.fold(0, (sum, leg) => sum + leg.passengers),
    );
  }

  final StaffHotelDeskStatus status;
  final String? hotelName;
  final List<ProgramTripSummary> onTheWay;
  final List<ProgramStay> atDesk;
  final List<HotelExpectedLeg> stillToLeave;

  /// Room labels by guest name.
  final Map<String, String> rooms;

  /// Guests checked in, once the room board has loaded.
  final int? checkedIn;

  /// Rooms still free across the hotel's blocks, once the room board has
  /// loaded.
  final int? roomsFree;
  final DateTime? generatedAt;

  /// More cars or expected parties than the desk shows so far.
  final bool moreCars;
  final bool moreExpected;

  /// The desk shows more than its first rows; Back to the first returns.
  final bool paged;

  /// People in cars on the way and still at the airport, over every row.
  final int stillToCome;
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
