import 'package:catch_host_app/programs/staff/staff_alerts_body.dart';
import 'package:catch_host_app/programs/staff/staff_arrivals_body.dart';
import 'package:catch_host_app/programs/staff/staff_arrivals_state.dart';
import 'package:catch_host_app/programs/staff/staff_assignments_body.dart';
import 'package:catch_host_app/programs/staff/staff_departures_body.dart';
import 'package:catch_host_app/programs/staff/staff_dispatch_body.dart';
import 'package:catch_host_app/programs/staff/staff_dispatch_state.dart';
import 'package:catch_host_app/programs/staff/staff_door_body.dart';
import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_desk_body.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_desk_state.dart';
import 'package:catch_host_app/programs/staff/staff_jobs_body.dart';
import 'package:catch_host_app/programs/staff/staff_jobs_state.dart';
import 'package:catch_host_app/programs/staff/staff_kept_rows.dart';
import 'package:catch_host_app/programs/staff/staff_lead_body.dart';
import 'package:catch_host_app/programs/staff/staff_lead_state.dart';
import 'package:catch_host_app/programs/staff/staff_saving_rows.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_arrival_sheet.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_door_guest_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/domain/travel_leg_revision.dart';
import 'package:catch_programmes/parts/staff_arrival_row.dart';
import 'package:catch_programmes/parts/staff_dispatch_car_card.dart';
import 'package:catch_programmes/parts/staff_hotel_trip_card.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/staff_fixtures.dart';
import '../../support/programs/staff_live_fixtures.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  CatchThemeMode theme = CatchThemeMode.night,
}) async {
  tester.view.physicalSize = const Size(390, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        theme: theme,
        child: CatchScreen(body: body),
      ),
    ),
  );
  await tester.pump();
}

const _empty = ProgramOperationOutboxSummary([]);

void main() {
  group('jobs', () {
    test('the greeter job leads while no door is open, the next function '
        'is the Sangeet and the rest wait under Later', () {
      final state = StaffJobsState.fromAccess(staffAccess(), now: staffDayNow);
      expect(state.onNow?.kind, StaffJobKind.greeter);
      expect(state.next?.placeId, staffSangeetId);
      expect(
        [for (final job in state.later) job.kind],
        [
          StaffJobKind.dispatch,
          StaffJobKind.hotel,
          StaffJobKind.lead,
          StaffJobKind.door,
        ],
      );
      expect(state.links, [StaffJobLink.alerts, StaffJobLink.trips]);
    });

    test('an open door takes the spotlight', () {
      final state = StaffJobsState.fromAccess(
        staffAccess(),
        now: staffNightNow,
      );
      expect(state.onNow?.kind, StaffJobKind.door);
      expect(state.onNow?.placeId, staffSangeetId);
    });

    testWidgets('the body opens the spotlight job, a later job and a link', (
      tester,
    ) async {
      final opened = <StaffJob>[];
      final links = <StaffJobLink>[];
      await _pump(
        tester,
        StaffJobsBody(
          state: StaffJobsState.fromAccess(staffAccess(), now: staffDayNow),
          onOpen: opened.add,
          onLink: links.add,
          onRetry: () {},
        ),
        theme: CatchThemeMode.day,
      );
      expect(find.text('Udaipur airport'), findsWidgets);
      expect(
        find.textContaining('266 coming · you check them in'),
        findsOneWidget,
      );
      await tester.tap(find.text('Open arrivals'));
      await tester.tap(find.text('Lakeview Haveli'));
      await tester.tap(find.text('Car trips'));
      expect(
        [for (final job in opened) job.kind],
        [StaffJobKind.greeter, StaffJobKind.hotel],
      );
      expect(links, [StaffJobLink.trips]);
    });
  });

  group('loading draws the page in grey', () {
    for (final (name, body) in [
      (
        'jobs',
        StaffJobsBody(
          state: const StaffJobsState.loading(),
          onOpen: (_) {},
          onLink: (_) {},
          onRetry: () {},
        ),
      ),
      (
        'hotel desk',
        StaffHotelDeskBody(
          state: const StaffHotelDeskState.loading(),
          now: staffDayNow,
          busy: const {},
          onArrived: (_) {},
          onGiveKeys: (_) {},
          onRooms: () {},
          onMoreCars: () {},
          onMoreExpected: () {},
          onUpdateGuests: () {},
          onUpdateCars: () {},
          onRetry: () {},
        ),
      ),
      (
        'lead',
        StaffLeadBody(
          state: const StaffLeadState.loading(),
          onOpenDoor: (_) {},
          onAlerts: () {},
          onRetry: () {},
        ),
      ),
      (
        'arrivals',
        StaffArrivalsBody(
          state: const StaffArrivalsState.loading(),
          onMove: (_, _) {},
          onOpen: (_) {},
          onUpdate: () {},
          onRetry: () {},
        ),
      ),
      (
        'departures',
        StaffDeparturesBody(
          status: StaffDeparturesStatus.loading,
          now: staffDayNow,
          onRetry: () {},
        ),
      ),
      (
        'dispatch',
        StaffDispatchBody(
          state: const StaffDispatchState.loading(),
          onUpdate: () {},
          onDispatch: (_) {},
          onRetry: () {},
        ),
      ),
      (
        'work',
        StaffAssignmentsBody(
          status: StaffAssignmentsStatus.loading,
          assignments: const [],
          onOpen: (_) {},
          onTeam: (_) {},
          onRetry: () {},
        ),
      ),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, body);
        expect(tester.takeException(), isNull);
        expect(find.byType(CatchSkeleton), findsWidgets);
      });
    }
  });

  group('arrivals', () {
    testWidgets('sorts the curb, the parties that need someone and those '
        'landing, and sends each move', (tester) async {
      final moves = <(String, StaffArrivalMove)>[];
      final opened = <ArrivalsRosterRow>[];
      await _pump(
        tester,
        StaffArrivalsBody(
          state: StaffArrivalsState.fromRoster(staffRoster(), outbox: _empty),
          onMove: (row, move) => moves.add((row.legId, move)),
          onOpen: opened.add,
          onUpdate: () {},
          onRetry: () {},
        ),
      );
      expect(
        find.text('7 at the curb · 7 still landing · 0 sent to hotels'),
        findsOneWidget,
      );
      // A diverted family is taken by someone first, not called out.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('staff-arrival-sharma')),
          matching: find.text('Take'),
        ),
      );
      // Handing back is a tap away, never where Take was.
      expect(find.text('Hand back'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey<String>('staff-arrival-mehra')),
      );
      expect(opened.single.legId, 'mehra');
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('staff-arrival-kapoor')),
          matching: find.text('Take'),
        ),
      );
      expect(moves, [
        ('sharma', StaffArrivalMove.claim),
        ('kapoor', StaffArrivalMove.claim),
      ]);
    });

    test('a saved claim shows as the party state until the server answers', () {
      final state = StaffArrivalsState.fromRoster(
        staffRoster(),
        outbox: ProgramOperationOutboxSummary([
          ProgramOperationOutboxEntry.legObservation(
            programId: staffProgramId,
            legId: 'kapoor',
            action: 'claim',
            clientOperationId: 'arrival_1_claim',
            createdAt: staffDayNow,
            expectedRevision: 3,
          ),
        ]),
      );
      final kapoor = state
          .shownIn(StaffArrivalPlace.atCurb)
          .singleWhere((arrival) => arrival.row.legId == 'kapoor');
      expect(kapoor.row.claimedByMe, isTrue);
      expect(kapoor.queued, ProgramOperationOutboxStatus.pending);
    });

    test('a party that comes out stays where it was until the list is asked '
        'for', () {
      final kept = StaffKeptRows<StaffArrivalPlace>();
      StaffArrivalsState arrivals(ProgramOperationOutboxSummary outbox) =>
          StaffArrivalsState.fromRoster(
            staffRoster(),
            outbox: outbox,
            kept: kept,
          );
      List<String> landing(StaffArrivalsState state) => [
        for (final arrival in state.shownIn(StaffArrivalPlace.landing))
          arrival.row.legId,
      ];
      final before = arrivals(_empty);
      final first = before.shownIn(StaffArrivalPlace.landing).first.row;
      final out = ProgramOperationOutboxSummary([
        ProgramOperationOutboxEntry.legObservation(
          programId: staffProgramId,
          legId: first.legId,
          action: 'markReady',
          clientOperationId: 'arrival_1_markReady',
          createdAt: staffDayNow,
          expectedRevision: first.revision,
        ),
      ]);
      final after = arrivals(out);
      expect(landing(after), landing(before));
      expect(after.curbParties, before.curbParties + 1);
      expect(after.moved, isTrue);
      kept.clear();
      expect(landing(arrivals(out)), landing(before).skip(1));
      expect(arrivals(out).moved, isFalse);
    });
  });

  group('dispatch', () {
    testWidgets('names each car from the roster and waits for parties '
        'still inside', (tester) async {
      final sent = <TransportGroupSuggestion>[];
      await _pump(
        tester,
        StaffDispatchBody(
          state: StaffDispatchState.fromPlan(
            staffPlan(),
            outbox: _empty,
            vehicleClasses: staffVehicles,
            roster: staffRoster(),
          ),
          onUpdate: () {},
          onDispatch: sent.add,
          onRetry: () {},
        ),
      );
      expect(find.text('6/6'), findsOneWidget);
      expect(find.text('The Mehra family · 4'), findsOneWidget);
      expect(find.text('Waiting for 3 more'), findsOneWidget);
      await tester.tap(find.text('Send it'));
      expect(sent.single.vehicleClassId, 'innova');
    });

    test('a refused car is not sent, and can be sent once looked at', () {
      final group = staffPlan().groups.first;
      StaffDispatchState cars(ProgramOperationOutboxStatus? status) =>
          StaffDispatchState.fromPlan(
            staffPlan(),
            outbox: ProgramOperationOutboxSummary([
              if (status != null)
                ProgramOperationOutboxEntry.fromJson({
                  ...ProgramOperationOutboxEntry.dispatch(
                    programId: staffProgramId,
                    pickupPointId: staffStationId,
                    vehicleClassId: group.vehicleClassId,
                    plateDisplay: 'RJ 27 TA 4471',
                    legIds: group.legIds,
                    destinationHotelId: group.destinationHotelId,
                    destinationLabel: group.destinationLabel,
                    expectedLegRevisions: [
                      for (final id in group.legIds)
                        DispatchLegRevision(legId: id, revision: 1),
                    ],
                    clientOperationId: 'dispatch_1',
                    createdAt: staffDayNow,
                  ).toJson(),
                  'status': status.name,
                }),
            ]),
            vehicleClasses: staffVehicles,
          );
      expect(
        cars(ProgramOperationOutboxStatus.pending).cars.first.stage,
        StaffDispatchCarStage.saved,
      );
      final refused = cars(ProgramOperationOutboxStatus.needsReview);
      expect(refused.cars.first.stage, StaffDispatchCarStage.refused);
      expect(cars(null).cars.first.stage, StaffDispatchCarStage.open);
    });

    test('a car that left keeps its place, with nothing to tap', () {
      final kept = StaffKeptRows<TransportGroupSuggestion>();
      StaffDispatchState cars(
        List<TransportGroupSuggestion> groups, {
        Set<String> sent = const {},
      }) => StaffDispatchState.fromPlan(
        ProgramTransportPlan(
          programId: staffPlan().programId,
          accessExpiresAt: null,
          pickupPointId: staffPlan().pickupPointId,
          generatedAt: staffPlan().generatedAt,
          groups: groups,
          unassigned: const [],
        ),
        outbox: _empty,
        vehicleClasses: staffVehicles,
        kept: kept,
        sent: sent,
      );
      final groups = staffPlan().groups;
      expect(cars(groups).moved, isFalse);
      final after = cars(
        groups.skip(1).toList(),
        sent: {groups.first.legIds.join('-')},
      );
      expect([for (final car in after.cars) car.group], groups);
      expect(after.cars.first.stage, StaffDispatchCarStage.sent);
      expect(after.moved, isTrue);
    });
  });

  group('hotel desk', () {
    testWidgets('counts, rooms by guest, Arrived and Give keys', (
      tester,
    ) async {
      final arrived = <String>[];
      final keys = <String>[];
      await _pump(
        tester,
        StaffHotelDeskBody(
          state: StaffHotelDeskState.fromInbound(
            staffInbound(),
            rooms: staffRooms(),
          ),
          now: staffDayNow,
          busy: const {},
          onArrived: (trip) => arrived.add(trip.tripId),
          onGiveKeys: (stay) => keys.add(stay.stayId),
          onRooms: () {},
          onMoreCars: () {},
          onMoreExpected: () {},
          onUpdateGuests: () {},
          onUpdateCars: () {},
          onRetry: () {},
        ),
      );
      expect(find.text('2 cars on the way'), findsOneWidget);
      expect(find.text('38'), findsOneWidget);
      expect(find.text('Room 214'), findsOneWidget);
      expect(find.textContaining('About 25 min'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('staff-hotel-trip-t1')),
          matching: find.text('Arrived'),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('staff-hotel-stay-bansal')),
          matching: find.text('Give keys'),
        ),
      );
      expect(arrived, ['t1']);
      expect(keys, ['bansal']);
    });
  });

  testWidgets('a car that goes from the list has not arrived', (tester) async {
    final trip = staffInbound().trips.first;
    Widget card({bool here = false}) => StaffHotelTripCard(
      trip: trip,
      now: staffDayNow,
      rooms: const {},
      gone: true,
      here: here,
      onArrived: () {},
    );
    await _pump(tester, card());
    expect(find.textContaining('No longer on the way'), findsOneWidget);
    expect(find.textContaining('Arrived'), findsNothing);
    await _pump(tester, card(here: true));
    expect(find.textContaining('Arrived'), findsOneWidget);
  });

  testWidgets('a party that left says so, with nothing to tap', (tester) async {
    await _pump(
      tester,
      StaffArrivalRow(
        row: arrivalRow(readiness: TravelLegReadiness.dispatched),
        onMove: (_) {},
        onOpen: () {},
      ),
    );
    expect(find.text('Sent'), findsOneWidget);
    expect(find.text('Take'), findsNothing);
  });

  testWidgets('handing a party back is in its sheet', (tester) async {
    final moves = <StaffArrivalMove>[];
    await _pump(
      tester,
      StaffArrivalSheet(
        row: staffRoster().rows.singleWhere((row) => row.legId == 'mehra'),
        blocked: false,
        onMove: moves.add,
        onClose: () {},
      ),
    );
    await tester.tap(find.text('Hand back'));
    expect(moves, [StaffArrivalMove.release]);
  });

  test('"They’re out" comes first once a party is due, and is never gone', () {
    final now = DateTime(2026, 12, 11, 12);
    ArrivalsRosterRow party({
      String? flight = '6E 2134',
      TravelLegFlightStatus status = TravelLegFlightStatus.scheduled,
      Duration curb = const Duration(hours: 1),
    }) => staffArrival(
      'rao',
      'The Rao family',
      3,
      flight: flight,
      flightStatus: status,
      readiness: TravelLegReadiness.expected,
      curbAt: now.add(curb),
    );
    for (final (row, due) in [
      (party(), false),
      (party(status: TravelLegFlightStatus.cancelled), false),
      (party(status: TravelLegFlightStatus.landed), true),
      // A car or a train has no flight to wait for.
      (party(flight: null), true),
      // Nobody follows this flight, so its time has to do.
      (party(curb: const Duration(minutes: -5)), true),
    ]) {
      final moves = staffArrivalMoves(row, now: now);
      expect(moves.first == StaffArrivalMove.ready, due);
      expect(moves, contains(StaffArrivalMove.ready));
    }
  });

  testWidgets('the row of a party still in the air offers to take it', (
    tester,
  ) async {
    await _pump(
      tester,
      StaffArrivalRow(
        row: staffArrival(
          'rao',
          'The Rao family',
          3,
          flight: '6E 2134',
          flightStatus: TravelLegFlightStatus.enroute,
          readiness: TravelLegReadiness.expected,
          curbAt: DateTime(2026, 12, 11, 13),
          mine: true,
        ),
        now: DateTime(2026, 12, 11, 12),
        onMove: (_) {},
        onOpen: () {},
      ),
    );
    expect(find.text('They’re out'), findsNothing);
  });

  test('a saved row waits until the page shows its change', () {
    final saving = StaffSavingRows();
    expect(saving.start('a', 1), isTrue);
    expect(saving.start('a', 1), isFalse);
    saving
      ..finish('a', saved: true)
      ..settle((_) => 1);
    expect(saving.ids, {'a'});
    saving.settle((_) => 2);
    expect(saving.ids, isEmpty);
    saving
      ..start('b', 1)
      ..finish('b', saved: false);
    expect(saving.ids, isEmpty);
  });

  group('door', () {
    testWidgets('shows who is in, the filters and Check in N, and opens a '
        'guest', (tester) async {
      final checkIns = <String>[];
      final opened = <String>[];
      await _pump(
        tester,
        StaffDoorBody(
          state: StaffDoorState.fromView(staffDoorView(), outbox: _empty),
          onFilter: (_) {},
          onSearch: (_) {},
          onSelect: (guest) => opened.add(guest.guestId),
          onCheckIn: (guest) => checkIns.add(guest.guestId),
          onUpdate: () {},
          onRetry: () {},
        ),
      );
      // The numbers count people, as the door does: four parties, eleven people.
      expect(find.bySemanticsLabel('Expected 11'), findsOneWidget);
      await tester.tap(find.text('Check in 2'));
      expect(checkIns, ['shah']);
      await tester.tap(
        find.byKey(const ValueKey<String>('staff-door-guest-mehra')),
      );
      expect(opened, ['mehra']);
    });

    testWidgets('the door says who answered what, and expects who said yes', (
      tester,
    ) async {
      final full = staffDoorView();
      ProgramDoorGuest guest(String id, ProgramRsvpStatus rsvp) =>
          ProgramDoorGuest(
            guestId: id,
            displayName: id,
            invited: true,
            rsvpStatus: rsvp,
            attendanceStatus: ProgramFunctionAttendanceStatus.expected,
            partySize: 2,
          );
      final state = StaffDoorState.fromView(
        ProgramDoorView(
          programId: full.programId,
          functionId: full.functionId,
          serverTime: full.serverTime,
          accessExpiresAt: full.accessExpiresAt,
          function: full.function,
          counts: full.counts,
          journal: const [],
          guests: [
            for (final rsvp in ProgramRsvpStatus.values) guest(rsvp.name, rsvp),
          ],
        ),
        outbox: _empty,
      );
      expect(state.headsUnder(StaffDoorFilter.expected), 2);
      expect(state.shown, hasLength(4));
      await _pump(
        tester,
        StaffDoorBody(
          state: state,
          onFilter: (_) {},
          onSearch: (_) {},
          onSelect: (_) {},
          onCheckIn: (_) {},
          onUpdate: () {},
          onRetry: () {},
        ),
      );
      for (final word in ['2 expected', 'Maybe', 'Not coming', 'No reply']) {
        expect(find.text(word), findsOneWidget);
      }
    });

    testWidgets('a family that is in can grow when more of them come', (
      tester,
    ) async {
      final parties = <int>[];
      final guest = staffDoorView().guests
          .firstWhere((guest) => guest.guestId == 'shah')
          .at(ProgramFunctionAttendanceStatus.checkedIn, partySize: 2);
      await _pump(
        tester,
        StaffDoorGuestSheet(
          guest: guest,
          saving: false,
          onCheckIn: parties.add,
          onUndo: () {},
          onNoShow: () {},
          onClose: () {},
        ),
      );
      await tester.tap(find.text('Save'));
      expect(parties, isEmpty, reason: 'nothing changed yet');
      await tester.tap(findByTooltip('One more'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      expect(parties, [3]);
      expect(find.text('Undo check-in'), findsOneWidget);
    });

    testWidgets('a guest opens to check in the number that came', (
      tester,
    ) async {
      final parties = <int>[];
      final view = staffDoorView();
      final guest = view.guests.singleWhere((g) => g.guestId == 'shah');
      await _pump(
        tester,
        StaffDoorGuestSheet(
          guest: guest,
          saving: false,
          onCheckIn: parties.add,
          onUndo: () {},
          onNoShow: () {},
          onClose: () {},
        ),
      );
      await tester.tap(findByTooltip('One more'));
      await tester.pump();
      await tester.tap(find.text('Check in 3'));
      expect(parties, [3]);
      expect(find.text('Undo check-in'), findsNothing);
    });

    testWidgets('a guest opens to undo, or to mark who did not come', (
      tester,
    ) async {
      final pressed = <String>[];
      final guests = staffDoorView().guests;
      for (final guest in [
        guests.firstWhere((guest) => guest.isCheckedIn),
        guests.singleWhere((guest) => guest.guestId == 'shah'),
      ]) {
        await _pump(
          tester,
          StaffDoorGuestSheet(
            key: ValueKey<String>(guest.guestId),
            guest: guest,
            saving: false,
            onCheckIn: (_) {},
            onUndo: () => pressed.add('undo'),
            onNoShow: () => pressed.add('noShow'),
            onClose: () {},
          ),
        );
        await tester.tap(
          find.text(guest.isCheckedIn ? 'Undo check-in' : 'Didn’t come'),
        );
      }
      expect(pressed, ['undo', 'noShow']);
    });

    test('a guest who is let in stays where they were, and reads as in '
        'before it is sent', () {
      final kept = StaffKeptRows<StaffDoorFilter>();
      final view = staffDoorView();
      StaffDoorState door(ProgramOperationOutboxSummary outbox) =>
          StaffDoorState.fromView(view, outbox: outbox, kept: kept);
      final before = door(_empty);
      final order = [for (final guest in before.shown) guest.guestId];
      final after = door(
        ProgramOperationOutboxSummary([
          ProgramOperationOutboxEntry.doorAction(
            programId: staffProgramId,
            functionId: view.functionId,
            guestId: order.first,
            action: 'checkIn',
            clientOperationId: 'door_1',
            createdAt: staffNightNow,
          ),
        ]),
      );
      expect([for (final guest in after.shown) guest.guestId], order);
      expect(after.shown.first.isCheckedIn, isTrue);
      expect(
        after.headsUnder(StaffDoorFilter.checkedIn),
        before.headsUnder(StaffDoorFilter.checkedIn) +
            (before.shown.first.partySize ?? 1),
      );
      expect(
        after.headsUnder(StaffDoorFilter.expected),
        before.headsUnder(StaffDoorFilter.expected) -
            (before.shown.first.partySize ?? 1),
      );
      expect(after.moved, isTrue);
      kept.clear();
      expect([
        for (final guest in door(after.outbox).shown) guest.guestId,
      ], order.skip(1));
    });

    for (final (filter, isIn, text) in [
      (StaffDoorFilter.expected, true, 'Nobody is left to check in.'),
      (StaffDoorFilter.expected, null, 'Nobody is on this list yet'),
      (StaffDoorFilter.checkedIn, false, 'Nobody is here yet.'),
      (StaffDoorFilter.walkIns, false, 'No walk-ins yet.'),
    ]) {
      testWidgets('an empty list says "$text"', (tester) async {
        final full = staffDoorView();
        await _pump(
          tester,
          StaffDoorBody(
            state: StaffDoorState.fromView(
              outbox: _empty,
              filter: filter,
              ProgramDoorView(
                programId: full.programId,
                functionId: full.functionId,
                serverTime: full.serverTime,
                accessExpiresAt: full.accessExpiresAt,
                function: full.function,
                counts: full.counts,
                journal: const [],
                guests: [
                  if (isIn != null)
                    ...full.guests
                        .where(
                          (guest) => guest.invited && guest.isCheckedIn == isIn,
                        )
                        .take(1),
                ],
              ),
            ),
            onFilter: (_) {},
            onSearch: (_) {},
            onSelect: (_) {},
            onCheckIn: (_) {},
            onUpdate: () {},
            onRetry: () {},
          ),
        );
        expect(find.text(text), findsOneWidget);
      });
    }

    test('Walk-ins counts the people not invited and the unsent ones', () {
      final state = StaffDoorState.fromView(
        staffDoorView(),
        outbox: ProgramOperationOutboxSummary([
          ProgramOperationOutboxEntry.walkIn(
            programId: staffProgramId,
            functionId: staffSangeetId,
            displayName: 'Tara Sen',
            partySize: 3,
            clientOperationId: 'walkin_1',
            createdAt: staffNightNow,
          ),
        ]),
      );
      expect(state.headsUnder(StaffDoorFilter.walkIns), 4);
      expect(state.headsUnder(StaffDoorFilter.checkedIn), 3);
      expect(state.headsUnder(StaffDoorFilter.expected), 11);
      expect(state.pendingWalkIns.single.name, 'Tara Sen');
    });
  });

  group('lead and alerts', () {
    testWidgets('the lead sees the next function and the run of show', (
      tester,
    ) async {
      final doors = <String>[];
      await _pump(
        tester,
        StaffLeadBody(
          state: StaffLeadState.fromAccess(staffAccess(), now: staffNightNow),
          onOpenDoor: (function) => doors.add(function.functionId),
          onAlerts: () {},
          onRetry: () {},
        ),
      );
      expect(find.text('in 63 min'), findsOneWidget);
      expect(find.text('184'), findsOneWidget);
      await tester.tap(find.text('Open its door'));
      expect(doors, ['dinner']);
    });

    testWidgets('alerts split into open, mine and done with actions', (
      tester,
    ) async {
      final actions = <String>[];
      var filter = StaffAlertsFilter.open;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => StaffAlertsBody(
            status: StaffAlertsStatus.content,
            board: staffLiveBoard(),
            onRetry: () {},
            filter: filter,
            onUpdate: () {},
            onFilter: (value) => setState(() => filter = value),
            onAction: (alert, action) =>
                actions.add('${alert.alertId}:${action.name}'),
          ),
        ),
      );
      expect(find.text('AI 471 was diverted'), findsOneWidget);
      expect(find.bySemanticsLabel('Open 2'), findsOneWidget);
      await tester.tap(find.text('I’ll take it'));
      await tester.tap(find.widgetWithText(CatchButton, 'Done'));
      expect(actions, ['flight_leg-1:claim', 'r1_functionLead:done']);
      await tester.tap(find.bySemanticsLabel('Done 1'));
      await tester.pump();
      expect(
        find.text('A car has waited 20 minutes at the airport'),
        findsOneWidget,
      );
      await tester.tap(find.text('Reopen'));
      expect(actions.last, 'r2_transportDispatcher:reopen');
      // What an alert is, only a page without any says.
      expect(find.textContaining('When a flight changes'), findsNothing);
    });

    testWidgets('an alert just taken says so, and the list can be asked for', (
      tester,
    ) async {
      var asked = 0;
      await _pump(
        tester,
        StaffAlertsBody(
          status: StaffAlertsStatus.content,
          board: staffLiveBoard(),
          acted: const {'flight_leg-1': ProgramAlertAction.claim},
          filter: StaffAlertsFilter.open,
          onFilter: (_) {},
          onAction: (_, _) {},
          onUpdate: () => asked++,
          onRetry: () {},
        ),
      );
      expect(find.text('Yours'), findsOneWidget);
      expect(find.text('I’ll take it'), findsNothing);
      await tester.tap(find.text('Update list'));
      expect(asked, 1);
    });

    testWidgets('departures list who leaves next and who is late', (
      tester,
    ) async {
      await _pump(
        tester,
        StaffDeparturesBody(
          status: StaffDeparturesStatus.content,
          roster: staffDepartures(),
          now: DateTime(2026, 12, 15, 9, 40),
          onRetry: () {},
        ),
      );
      expect(
        find.textContaining('14 leave in the next 3 hours'),
        findsOneWidget,
      );
      expect(find.text('The Mehra family'), findsOneWidget);
      expect(find.textContaining('Still in room'), findsOneWidget);
      expect(find.text('Sana Khan'), findsNothing);
      expect(find.textContaining('Next car'), findsOneWidget);
      expect(find.textContaining('3 late checkouts'), findsOneWidget);
    });
  });
}
