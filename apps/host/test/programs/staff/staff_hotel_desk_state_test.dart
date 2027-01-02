import 'package:catch_host_app/programs/staff/staff_hotel_desk_state.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/staff_fixtures.dart';

void main() {
  ProgramHotelInbound inbound(int expected) {
    final base = staffInbound();
    return ProgramHotelInbound(
      programId: base.programId,
      accessExpiresAt: base.accessExpiresAt,
      hotelId: base.hotelId,
      hotelName: base.hotelName,
      generatedAt: base.generatedAt,
      trips: base.trips,
      expectedLegs: [
        for (var i = 0; i < expected; i++)
          HotelExpectedLeg(
            legId: 'leg$i',
            guestDisplayName: 'Guest $i',
            partyLabel: null,
            passengers: 2,
            curbAt: null,
            readiness: TravelLegReadiness.expected,
          ),
      ],
    );
  }

  test('a long live list shows its first rows and offers the rest', () {
    final board = inbound(60);
    final first = StaffHotelDeskState.fromInbound(board, expectedShown: 25);
    expect(first.stillToLeave, hasLength(25));
    expect(first.moreExpected, isTrue);
    expect(first.moreCars, isFalse);
    final more = StaffHotelDeskState.fromInbound(board, expectedShown: 50);
    expect(more.stillToLeave, hasLength(50));
    expect(more.moreExpected, isTrue);
    final all = StaffHotelDeskState.fromInbound(board, expectedShown: 75);
    expect(all.stillToLeave, hasLength(60));
    expect(all.moreExpected, isFalse);
  });

  test('a guest with keys and a car that came stay; new ones wait', () {
    final cars = StaffKeptRows<ProgramTripSummary>();
    final guests = StaffKeptRows<ProgramStay>();
    StaffHotelDeskState desk(
      List<ProgramTripSummary> trips,
      List<ProgramStay> stays,
    ) => StaffHotelDeskState.fromInbound(
      ProgramHotelInbound(
        programId: staffInbound().programId,
        hotelId: staffInbound().hotelId,
        accessExpiresAt: null,
        hotelName: staffInbound().hotelName,
        generatedAt: staffInbound().generatedAt,
        trips: trips,
        expectedLegs: const [],
      ),
      rooms: ProgramHotelRooms(
        programId: staffRooms().programId,
        hotelId: staffRooms().hotelId,
        hotelName: staffRooms().hotelName,
        accessExpiresAt: null,
        unplacedGuests: const [],
        generatedAt: staffRooms().generatedAt,
        roomBlocks: const [],
        stays: stays,
      ),
      keptCars: cars,
      keptGuests: guests,
    );
    final trips = staffInbound().trips;
    final waiting = desk(trips, staffRooms().stays).atDesk;
    cars.clear();
    guests.clear();

    expect(desk(trips, const []).carsMoved, isFalse);
    final after = desk(trips.skip(1).toList(), waiting);
    expect(after.cars, trips);
    expect(after.carsOnTheWay, isNot(contains(trips.first.tripId)));
    expect(after.atDesk, isEmpty);
    expect(after.carsMoved, isTrue);
    expect(after.newCars, 0);
    expect(after.newGuests, waiting.length);
    cars.clear();
    guests.clear();
    final asked = desk(trips.skip(1).toList(), waiting);
    expect(asked.atDesk, waiting);
    expect(asked.carsMoved || asked.guestsMoved, isFalse);
  });

  test('two guests of one name show both rooms, never just one', () {
    ProgramStay stay(
      String id,
      String name,
      String? room, [
      ProgramStayStatus status = ProgramStayStatus.confirmed,
    ]) => ProgramStay(
      stayId: id,
      guestId: id,
      guestDisplayName: name,
      roomBlockId: null,
      roomLabel: room,
      status: status,
      startsAt: null,
      endsAt: null,
      roomReadyAt: null,
      hotelArrivedAt: null,
      revision: 1,
    );
    final rooms = staffRooms();
    final desk = StaffHotelDeskState.fromInbound(
      staffInbound(),
      rooms: ProgramHotelRooms(
        programId: rooms.programId,
        hotelId: rooms.hotelId,
        hotelName: rooms.hotelName,
        accessExpiresAt: null,
        unplacedGuests: const [],
        generatedAt: rooms.generatedAt,
        roomBlocks: const [],
        stays: [
          stay('1', 'Priya Shah', '214'),
          stay('2', 'Priya Shah', '302'),
          stay('3', 'Dev Kapoor', '110', ProgramStayStatus.cancelled),
          stay('4', 'Dev Kapoor', '118'),
          stay('5', 'Meera Iyer', null),
        ],
      ),
    );
    expect(desk.rooms, {'Priya Shah': '214 / 302', 'Dev Kapoor': '118'});
    expect(StaffHotelDeskState.fromInbound(staffInbound()).rooms, isNull);
  });

  test('the people still to come count every row, shown or not', () {
    final board = inbound(60);
    final cars = StaffHotelDeskState.fromInbound(
      board,
    ).cars.fold(0, (sum, trip) => sum + trip.passengerCount);
    expect(
      StaffHotelDeskState.fromInbound(board, expectedShown: 5).stillToCome,
      cars + 120,
    );
  });
}
