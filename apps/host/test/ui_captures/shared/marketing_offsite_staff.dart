// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// A company offsite in Goa on its first day, as the ground team sees it: who
// is landing at the airport, and the cars on their way to the hotel. The same
// fictional weekend as the itinerary link (WebCapturesProgramme.stories.tsx).

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/program_operations_controller.dart';
import 'package:catch_host_app/programs/staff/staff_arrivals_screen.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_desk_screen.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../support/programs/staff_fixtures.dart'
    show staffArrival, staffVehicles;

const _programId = 'offsite-goa';
const _airportId = 'goi';
const _hotelId = 'sandbar';
const _hotelName = 'Sandbar Cove Resort';

/// Friday 15 January, just after noon.
final _now = DateTime(2027, 1, 15, 12, 10);
final _grantEnds = DateTime(2027, 1, 18);

ProgramDutyAssignment _duty(
  ProgramStaffDuty duty, {
  Set<String> stations = const {},
  Set<String> hotels = const {},
}) => ProgramDutyAssignment(
  duty: duty,
  pickupPointIds: stations,
  hotelIds: hotels,
  functionIds: const {},
  expiresAt: _grantEnds,
);

final _access = ProgramWorkAccess(
  programId: _programId,
  organizerId: 'design-offsites',
  title: 'ByteBanyan Goa Offsite',
  kind: ProgramKind.corporate,
  timezone: 'Asia/Kolkata',
  status: ProgramStatus.active,
  actorRole: ProgramActorRole.staff,
  duties: [
    _duty(ProgramStaffDuty.airportGreeter, stations: {_airportId}),
    _duty(ProgramStaffDuty.hotelDesk, hotels: {_hotelId}),
  ],
  grantExpiresAt: _grantEnds,
  capabilities: const {},
  pickupPoints: const [
    ProgramStation(
      pickupPointId: _airportId,
      label: 'Goa airport',
      kind: 'airport',
      iataCode: 'GOI',
    ),
  ],
  hotels: const [ProgramHotel(hotelId: _hotelId, name: _hotelName)],
  functions: const [],
  vehicleClasses: staffVehicles,
);

ArrivalsRosterRow _team(
  String id,
  String name,
  int people,
  DateTime curbAt, {
  TravelLegReadiness readiness = TravelLegReadiness.ready,
  TravelLegFlightStatus flightStatus = TravelLegFlightStatus.landed,
  String? flight,
  String? origin,
  bool mine = false,
}) => staffArrival(
  id,
  name,
  people,
  readiness: readiness,
  flightStatus: flightStatus,
  flight: flight,
  origin: origin,
  curbAt: curbAt,
  destination: _hotelName,
  destinationHotelId: _hotelId,
  mine: mine,
);

final _roster = ProgramArrivalsRoster(
  programId: _programId,
  accessExpiresAt: _grantEnds,
  pickupPointId: _airportId,
  generatedAt: _now,
  vehicleClasses: staffVehicles,
  rows: [
    _team(
      'design',
      'Design team',
      3,
      DateTime(2027, 1, 15, 11, 58),
      mine: true,
    ),
    _team('sales', 'Sales team', 6, DateTime(2027, 1, 15, 12, 4)),
    _team('founders', 'Kavya and Rohan', 2, DateTime(2027, 1, 15, 12, 8)),
    _team(
      'engineering',
      'Engineering team',
      11,
      DateTime(2027, 1, 15, 12, 25),
      readiness: TravelLegReadiness.expected,
      flightStatus: TravelLegFlightStatus.enroute,
      flight: 'ZZ 2134',
      origin: 'BLR',
    ),
    _team(
      'support',
      'Support team',
      5,
      DateTime(2027, 1, 15, 12, 50),
      readiness: TravelLegReadiness.expected,
      flightStatus: TravelLegFlightStatus.delayed,
      flight: 'ZZ 615',
      origin: 'DEL',
    ),
    _team(
      'finance',
      'Finance team',
      4,
      DateTime(2027, 1, 15, 13, 20),
      readiness: TravelLegReadiness.expected,
      flightStatus: TravelLegFlightStatus.enroute,
      flight: 'ZZ 469',
      origin: 'BOM',
    ),
  ],
);

ProgramTripSummary _trip(
  String id,
  String vehicle,
  String plate,
  int minutesAway,
  List<String> names,
) => ProgramTripSummary(
  tripId: id,
  pickupPointId: _airportId,
  destinationHotelId: _hotelId,
  destinationLabel: _hotelName,
  vehicleClassId: 'innova',
  vehicleClassLabel: vehicle,
  manifestSource: TransportManifestSource.dispatchSnapshot,
  plateDisplay: plate,
  vendorId: 'salt-air',
  vendorName: 'Salt Air Cabs',
  status: TransportTripStatus.enRoute,
  passengerCount: names.length,
  departedAt: _now.subtract(const Duration(minutes: 20)),
  arrivedAt: null,
  estimatedArriveAt: _now.add(Duration(minutes: minutesAway)),
  voidReason: null,
  guestNames: names,
  revision: 1,
);

final _inbound = ProgramHotelInbound(
  programId: _programId,
  accessExpiresAt: _grantEnds,
  hotelId: _hotelId,
  hotelName: _hotelName,
  generatedAt: _now,
  trips: [
    _trip('car-1', 'Innova', 'GA 00 T 4471', 6, [
      'Kavya Iyer',
      'Dev Patel',
      'Sana Khan',
    ]),
    _trip('car-2', 'Tempo Traveller', 'GA 00 T 0912', 18, [
      'Meera Nair',
      'Arjun Iyer',
      'Tara Menon',
      'Neel Shah',
      'Zoya Ali',
      'Sam Thomas',
    ]),
  ],
  expectedLegs: [
    HotelExpectedLeg(
      legId: 'engineering',
      guestDisplayName: 'Kabir Rao',
      partyLabel: 'Engineering team',
      passengers: 11,
      curbAt: DateTime(2027, 1, 15, 12, 25),
      readiness: TravelLegReadiness.expected,
    ),
  ],
);

ProgramStay _stay(
  String id,
  String name,
  String room, {
  bool checkedIn = false,
}) => ProgramStay(
  stayId: id,
  guestId: 'g-$id',
  guestDisplayName: name,
  roomBlockId: 'block',
  roomLabel: room,
  status: checkedIn ? ProgramStayStatus.checkedIn : ProgramStayStatus.confirmed,
  startsAt: null,
  endsAt: null,
  roomReadyAt: null,
  hotelArrivedAt: null,
  revision: 2,
);

final _rooms = ProgramHotelRooms(
  programId: _programId,
  hotelId: _hotelId,
  hotelName: _hotelName,
  accessExpiresAt: _grantEnds,
  generatedAt: _now,
  roomBlocks: [
    ProgramRoomBlock(
      roomBlockId: 'block',
      label: 'Offsite block',
      roomType: 'Sea view twin',
      totalRooms: 42,
      assignedCount: 40,
      remainingRooms: 2,
      heldForGroupIds: const [],
      startsAt: DateTime(2027, 1, 15),
      endsAt: DateTime(2027, 1, 17),
    ),
  ],
  stays: [
    _stay('kavya', 'Kavya Iyer', '204'),
    _stay('dev', 'Dev Patel', '206'),
    _stay('sana', 'Sana Khan', '208'),
    _stay('meera', 'Meera Nair', '112'),
    _stay('arjun', 'Arjun Iyer', '114'),
    _stay('tara', 'Tara Menon', '116'),
    for (var index = 0; index < 14; index++)
      _stay('in-$index', 'Guest $index', '${300 + index}', checkedIn: true),
  ],
  unplacedGuests: const [],
);

({T value, DateTime? snapshotAt, DateTime? snapshotExpiresAt}) _live<T>(
  T value,
) => (value: value, snapshotAt: null, snapshotExpiresAt: null);

/// Every read the two screens make, answered with the offsite.
List<Object> marketingOffsiteOverrides() => [
  uidProvider.overrideWith((ref) => Stream.value('pooja')),
  isObviouslyOfflineProvider.overrideWithValue(false),
  programOperationsStateProvider(
    _programId,
  ).overrideWithValue(const AsyncData(ProgramOperationsState())),
  programWorkEntryProvider(
    _programId,
    null,
  ).overrideWithValue(AsyncData(_live(_access))),
  programArrivalsRosterViewProvider(
    _programId,
    _airportId,
  ).overrideWithValue(AsyncData(_live(_roster))),
  programHotelInboundStreamProvider(
    _programId,
    _hotelId,
  ).overrideWithValue(AsyncData(_inbound)),
  programHotelRoomsProvider(
    _programId,
    _hotelId,
  ).overrideWithValue(AsyncData(_rooms)),
];

Widget marketingOffsiteArrivalsCapture() => const StaffArrivalsScreen(
  programId: _programId,
  pickupPointId: _airportId,
  stationLabel: 'Goa airport',
);

Widget marketingOffsiteHotelDeskCapture() => StaffHotelDeskScreen(
  programId: _programId,
  hotelId: _hotelId,
  now: () => _now,
);
