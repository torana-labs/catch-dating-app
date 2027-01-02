import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_fixtures.dart';

void main() {
  group('HostProgramState', () {
    test('groups the schedule by day in time order', () {
      final days = plannerState.days;
      expect(days.map((d) => d.$1.day), [12, 13, 14]);
      expect(days.first.$2.map((f) => f.name), ['Mehendi', 'Sangeet']);
    });

    test('an everyone function invites a guest with no row', () {
      final sangeet = plannerState.function('sangeet')!;
      final replies = plannerState.replies(sangeet);
      expect(replies.invited, 14);
      expect(replies.coming, 9);
      expect(replies.maybe, 2);
      expect(replies.noReply, 3);
    });

    test('a hand-picked function counts only the invited', () {
      final haldi = plannerState.function('haldi')!;
      expect(plannerState.replies(haldi).invited, 5);
    });

    test('a household cell reads everyone, some, maybe, no reply and none', () {
      final mehra = plannerState.household('mehra')!;
      expect(mehra.groups, ['Aditi’s side', 'College friends']);
      expect(mehra.cells.map((c) => c.kind), [
        HostProgramCellKind.everyone,
        HostProgramCellKind.everyone,
        HostProgramCellKind.notInvited,
        HostProgramCellKind.everyone,
        HostProgramCellKind.some,
      ]);
      expect(
        plannerState.household('shah')!.cells.first.kind,
        HostProgramCellKind.maybe,
      );
      expect(
        plannerState.household('iyer')!.cells.first.kind,
        HostProgramCellKind.noReply,
      );
      expect(
        plannerState.household('singh')!.cells.last.kind,
        HostProgramCellKind.none,
      );
    });

    test('households still to reply are the ones with a pending member', () {
      expect(plannerState.waitingHouseholds, 3);
      expect(
        plannerState.filtered(HostProgramGuestFilter.noReply).map((h) => h.id),
        ['iyer', 'kapoor', 'khan'],
      );
    });

    test('nobody owes an answer for a function that is off', () {
      final off = [
        for (final function in plannerFunctions)
          function.functionId == 'mehendi'
              ? OrganizerFunctionDetail(
                  functionId: function.functionId,
                  name: function.name,
                  startsAt: function.startsAt,
                  endsAt: function.endsAt,
                  venueName: function.venueName,
                  status: ProgramFunctionStatus.cancelled,
                  invitationMode: function.invitationMode,
                  checkInEnabled: function.checkInEnabled,
                  revision: function.revision,
                )
              : function,
      ];
      final detail = plannerState.detail!;
      final state = HostProgramState(
        status: HostProgramStatus.ready,
        detail: OrganizerProgramDetail(
          program: detail.program,
          functions: off,
          pickupPoints: detail.pickupPoints,
          hotels: detail.hotels,
          counts: detail.counts,
        ),
        guests: plannerGuests,
      );
      // Dev answered for everything but the Mehendi.
      expect(state.filtered(HostProgramGuestFilter.noReply).map((h) => h.id), [
        'iyer',
        'khan',
      ]);
      expect(state.functions, hasLength(5));
      expect(state.people.first.replies, hasLength(4));
      expect(state.household('kapoor')!.cells, hasLength(4));
    });

    test('guests in no household are counted among those still to reply', () {
      expect(plannerState.waitingGuests, isNull);
      expect(plannerLooseGuests.waitingHouseholds, 0);
      expect(plannerLooseGuests.waitingGuests, 3);
    });

    test('those coming count the people they bring', () {
      final state = HostProgramState(
        status: HostProgramStatus.ready,
        detail: plannerState.detail,
        guests: ProgramGuestListPage(
          programId: plannerProgramId,
          groups: const [],
          households: const [],
          guests: plannerGuests.guests,
          functionGuests: [
            for (final (id, rsvp, party) in const [
              ('neha', 'attending', 3),
              ('raj', 'attending', null),
              ('meera', 'maybe', 2),
            ])
              ProgramFunctionGuestRow(
                guestId: id,
                functionId: 'sangeet',
                invited: true,
                rsvpStatus: rsvp,
                attendanceStatus: 'unknown',
                partySize: party,
              ),
          ],
        ),
      );
      final replies = state.replies(state.function('sangeet')!);
      expect((replies.coming, replies.people), (2, 4));
    });

    test('people are listed by name with their household and groups', () {
      final people = plannerState.people;
      expect(people, hasLength(14));
      expect(people.first.guest.displayName, 'Anita Kapoor');
      expect(people.first.household, 'The Kapoor family');
      expect(people.first.groups, ['Kabir’s side']);
      expect(
        plannerState
            .filteredPeople(HostProgramGuestFilter.noReply)
            .map((p) => p.guest.guestId),
        ['dev', 'imran', 'meera', 'sana'],
      );
    });

    test('only people with no household are suggested as one', () {
      expect(plannerState.householdSuggestions, isEmpty);
      final suggestion = plannerLooseGuests.householdSuggestions.single;
      expect(suggestion.lastName, 'Mehra');
      expect(suggestion.guests.map((g) => g.guestId), ['neha', 'raj']);
    });

    test('days to go count from the first day', () {
      expect(plannerState.daysToGo(plannerNow), 45);
    });
  });

  test('a hotel needs an address before it can be saved', () {
    const hotel = HostProgramSetupDraft(name: 'Lake Palace');
    expect(hotel.readyFor(HostProgramSetupKind.hotel), isFalse);
    expect(hotel.readyFor(HostProgramSetupKind.pickup), isTrue);
    expect(
      hotel
          .copyWith(address: 'Pichola Road')
          .readyFor(HostProgramSetupKind.hotel),
      isTrue,
    );
  });

  test('an airport code is empty or three letters', () {
    HostProgramSetupDraft draft(String code) =>
        HostProgramSetupDraft(name: 'Arrivals', code: code);
    expect(draft('').ready, isTrue);
    expect(draft('idr').ready, isTrue);
    expect(draft('ID').ready, isFalse);
    expect(draft('T3A').ready, isFalse);
    expect(
      draft('ID').copyWith(pickupKind: HostProgramPickupKind.railway).ready,
      isTrue,
    );
  });

  test('a page that needs the guests waits for them, or says they failed', () {
    HostProgramState state({Object? error}) => HostProgramState(
      status: HostProgramStatus.ready,
      detail: plannerState.detail,
      error: error,
    );
    expect(plannerState.guestsStatus, HostProgramStatus.ready);
    expect(state().guestsStatus, HostProgramStatus.loading);
    expect(state(error: 'offline').guestsStatus, HostProgramStatus.error);
  });

  group('HostProgramTravelState', () {
    test('counts people, flights and the missing', () {
      expect(plannerTravel.flyingIn, 19);
      expect(plannerTravel.known, 13);
      // One journey with no time, a diverted flight with five people, and the
      // 14 guests with no journey.
      expect(plannerTravel.missing, 20);
      expect(plannerTravel.needsYou.map((r) => r.legId), ['l3', 'l5']);
    });

    test('a guest nobody has travel details for is missing', () {
      ProgramGuestRow guest(
        String id,
        String? home, [
        String rsvp = 'pending',
      ]) => ProgramGuestRow(
        guestId: id,
        displayName: id,
        householdId: home,
        groupIds: const [],
        invitationStatus: 'invited',
        rsvpStatus: rsvp,
        revision: 1,
      );
      HostProgramTravelState travel(ProgramGuestListPage? guests) =>
          HostProgramTravelState(
            program: HostProgramState(
              status: HostProgramStatus.ready,
              detail: plannerState.detail,
              guests: guests,
            ),
            roster: ProgramArrivalsRoster(
              programId: plannerProgramId,
              accessExpiresAt: null,
              pickupPointId: null,
              generatedAt: plannerNow,
              vehicleClasses: const [],
              // The first arrival is for the four of the l1 family.
              rows: [plannerTravel.rows.first],
            ),
          );
      final page = ProgramGuestListPage(
        programId: plannerProgramId,
        guests: [
          guest('l1', 'mehra'),
          guest('m2', 'mehra'),
          guest('m3', 'mehra'),
          guest('alone', null),
          guest('away', null, 'declined'),
        ],
        households: const [],
        functionGuests: const [],
        groups: const [],
      );
      expect(travel(page).missing, 1);
      // Not a number until the guests are read.
      expect(travel(null).missing, isNull);
    });

    test('departures are listed by the day guests leave their hotel', () {
      expect(plannerTravel.departureDays, [
        (day: DateTime(2026, 12, 15), people: 4),
        (day: null, people: 2),
      ]);
      expect(
        plannerTravel
            .departuresOn(DateTime(2026, 12, 15))
            .map((row) => row.legId),
        ['d2', 'd1'],
      );
      expect(plannerTravel.departuresOn(null).single.legId, 'd3');
    });

    test('finds the busiest day and its two-hour windows', () {
      final busiest = plannerTravel.busiest!;
      expect(busiest.day, DateTime(2026, 12, 11));
      expect(busiest.people, 9);
      expect(plannerTravel.windows(busiest.day), [(8, 4), (10, 3), (12, 2)]);
    });
  });

  group('HostProgramRoomsState', () {
    test('adds up the blocks and finds the suggestions', () {
      expect(plannerRooms.held, 10);
      expect(plannerRooms.placed, 7);
      expect(plannerRooms.waiting, hasLength(3));
      expect(plannerRooms.suggested.map((g) => g.guestId), ['priya', 'rohan']);
      expect(plannerRooms.staysIn(plannerRooms.blocks.first), hasLength(4));
    });
  });
}
