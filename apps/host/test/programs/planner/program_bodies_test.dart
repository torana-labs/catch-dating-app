import 'package:catch_host_app/programs/planner/program_body.dart';
import 'package:catch_host_app/programs/planner/program_function_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_desktop_body.dart';
import 'package:catch_host_app/programs/planner/program_household_body.dart';
import 'package:catch_host_app/programs/planner/program_rooms_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_body.dart';
import 'package:catch_host_app/programs/planner/program_trips_body.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_fixtures.dart';
import 'planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('the workspace lists each day and opens a function', (
    tester,
  ) async {
    String? opened;
    var waiting = 0;
    await pumpPlannerBody(
      tester,
      HostProgramBody(
        state: plannerState,
        onOpenFunction: (function) => opened = function.functionId,
        onAddFunction: () {},
        onWaiting: () => waiting++,
        onRetry: () {},
      ),
    );
    // The name is in the bar above.
    expect(find.text('Aditi and Kabir’s wedding'), findsNothing);
    expect(find.textContaining('312 guests · 118 households'), findsOneWidget);
    expect(find.text('Sat 12 Dec'), findsOneWidget);
    expect(
      find.textContaining('9 of 14 coming · 3 haven’t replied'),
      findsOneWidget,
    );
    await tester.tap(find.text('Sangeet'));
    expect(opened, 'sangeet');
    await tester.tap(find.text('3 households haven’t replied'));
    expect(waiting, 1);
  });

  testWidgets('a wedding with no functions offers a starter schedule', (
    tester,
  ) async {
    var started = 0;
    HostProgramBody body(HostProgramState state) => HostProgramBody(
      state: state,
      onOpenFunction: (_) {},
      onAddFunction: () {},
      onStarterSchedule: () => started++,
      onWaiting: () {},
      onRetry: () {},
    );
    final starter = find.byKey(const ValueKey('host-programme-starter'));
    await pumpPlannerBody(
      tester,
      body(
        HostProgramState(
          status: HostProgramStatus.ready,
          detail: OrganizerProgramDetail(
            program: plannerState.program!,
            functions: const [],
            pickupPoints: const [],
            hotels: const [],
            counts: plannerState.detail!.counts,
          ),
        ),
      ),
    );
    await tester.tap(starter);
    expect(started, 1);

    await pumpPlannerBody(tester, body(plannerState));
    expect(starter, findsNothing);
  });

  testWidgets('a loading workspace draws its outlines, and nothing in them can '
      'be tapped', (tester) async {
    await pumpPlannerBody(
      tester,
      HostProgramBody(
        state: const HostProgramState.loading(),
        onOpenFunction: (_) => fail('an outline opened'),
        onAddFunction: null,
        onWaiting: () {},
        onRetry: () {},
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('Check your schedule'), findsNothing);
    final days = tester.widgetList(find.byType(CatchTimelineList)).toList();
    expect(days, isNotEmpty);
    for (final day in days) {
      await tester.tapAt(
        tester.getTopLeft(find.byWidget(day)) + const Offset(40, 20),
      );
    }
  });

  testWidgets('the workspace shows the error with Try again', (tester) async {
    var retried = 0;
    await pumpPlannerBody(
      tester,
      HostProgramBody(
        state: const HostProgramState(status: HostProgramStatus.error),
        onOpenFunction: (_) {},
        onAddFunction: null,
        onWaiting: () {},
        onRetry: () => retried++,
      ),
    );
    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('the function picks who is invited and cancels', (tester) async {
    HostProgramInvitation? invitation;
    var cancelled = 0;
    await pumpPlannerBody(
      tester,
      HostProgramFunctionBody(
        state: plannerState,
        functionId: 'sangeet',
        onInvitation: (value) => invitation = value,
        onOpenDoor: () {},
        onCancel: () => cancelled++,
        onRetry: () {},
      ),
    );
    expect(find.text('Durbar hall, Lakeview Haveli'), findsWidgets);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-invitation-everyone')),
    );
    expect(invitation, isNull);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-invitation-handPicked')),
    );
    expect(invitation, HostProgramInvitation.handPicked);
    await tester.ensureVisible(
      find.byKey(const ValueKey('host-programme-function-cancel')),
    );
    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-cancel')),
    );
    expect(cancelled, 1);
  });

  testWidgets('the guest list filters to no reply', (tester) async {
    HostProgramGuestFilter? filter;
    String? household;
    await pumpPlannerBody(
      tester,
      HostProgramGuestsBody(
        state: plannerState,
        layout: HostProgramGuestLayout.households,
        onLayout: (_) {},
        filter: HostProgramGuestFilter.noReply,
        onFilter: (value) => filter = value,
        onOpenHousehold: (value) => household = value.id,
        onRetry: () {},
      ),
    );
    expect(find.text('The Kapoor family'), findsOneWidget);
    expect(find.text('The Mehra family'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-filter-noReply')),
    );
    expect(filter, HostProgramGuestFilter.all);
    await tester.tap(find.text('The Kapoor family'));
    expect(household, 'kapoor');
  });

  testWidgets('the desktop guest list is a table', (tester) async {
    await pumpPlannerBody(
      tester,
      HostProgramGuestsDesktopBody(
        state: plannerState,
        layout: HostProgramGuestLayout.households,
        onLayout: (_) {},
        filter: HostProgramGuestFilter.all,
        onFilter: (_) {},
        onOpenHousehold: (_) {},
        onRetry: () {},
      ),
      size: plannerDesktop,
    );
    expect(find.text('Showing 6 of 6 households'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('host-programme-row-mehra')),
      findsOneWidget,
    );
  });

  testWidgets('a household sends its link again', (tester) async {
    var sent = 0;
    await pumpPlannerBody(
      tester,
      HostProgramHouseholdBody(
        state: plannerState,
        householdId: 'mehra',
        onCall: (_) {},
        onSendLink: () => sent++,
        onRetry: () {},
      ),
    );
    expect(find.text('Kamla Mehra'), findsOneWidget);
    expect(
      find.textContaining('4 guests · Replied for everyone'),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('host-programme-household-link')),
    );
    expect(sent, 1);
  });

  testWidgets('a household member opens their answers to change them', (
    tester,
  ) async {
    String? edited;
    await pumpPlannerBody(
      tester,
      HostProgramHouseholdBody(
        state: plannerState,
        householdId: 'mehra',
        onCall: (_) {},
        onSendLink: () {},
        onRetry: () {},
        onEditMember: (member) => edited = member.guestId,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('host-programme-member-kamla')));
    expect(edited, 'kamla');
  });

  testWidgets('people come first, each with their household and replies', (
    tester,
  ) async {
    HostProgramGuestLayout? layout;
    String? opened;
    await pumpPlannerBody(
      tester,
      HostProgramGuestsBody(
        state: plannerState,
        layout: HostProgramGuestLayout.people,
        onLayout: (value) => layout = value,
        filter: HostProgramGuestFilter.noReply,
        onFilter: (_) {},
        onOpenHousehold: (_) {},
        onRetry: () {},
        onOpenGuest: (guest) => opened = guest.guestId,
      ),
    );
    // Dev has not answered for one function; the rest of his family has.
    final dev = find.byKey(const ValueKey('host-programme-guest-dev'));
    expect(dev, findsOneWidget);
    expect(
      find.text('No reply: Mehendi\nThe Kapoor family · Kabir’s side'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('host-programme-guest-anita')),
      findsNothing,
    );
    await tester.tap(dev);
    expect(opened, 'dev');
    await tester.tap(find.byKey(const ValueKey('host-program-guests-layout')));
    await pumpFeatureUi(tester);
    await tester.tap(find.textContaining(RegExp(r'^Households \d+$')));
    await pumpFeatureUi(tester);
    expect(layout, HostProgramGuestLayout.households);
  });

  testWidgets('a wide window lists people too', (tester) async {
    String? opened;
    await pumpPlannerBody(
      tester,
      HostProgramGuestsDesktopBody(
        state: plannerState,
        layout: HostProgramGuestLayout.people,
        onLayout: (_) {},
        filter: HostProgramGuestFilter.all,
        onFilter: (_) {},
        onOpenHousehold: (_) {},
        onRetry: () {},
        onOpenGuest: (guest) => opened = guest.guestId,
      ),
      size: plannerDesktop,
    );
    final kamla = find.byKey(const ValueKey('host-programme-guest-kamla'));
    await tester.ensureVisible(kamla);
    await tester.tap(find.text('Kamla Mehra'));
    expect(opened, 'kamla');
    expect(find.text('Showing 14 of 14 guests'), findsOneWidget);
  });

  testWidgets('one button adds guests, and a group opens', (tester) async {
    var added = 0;
    String? opened = 'none';
    await pumpPlannerBody(
      tester,
      HostProgramGuestsBody(
        state: plannerState,
        layout: HostProgramGuestLayout.people,
        onLayout: (_) {},
        filter: HostProgramGuestFilter.all,
        onFilter: (_) {},
        onOpenHousehold: (_) {},
        onRetry: () {},
        groups: plannerGuests.groups,
        onAddGuests: () => added++,
        onEditGroup: (group) => opened = group?.groupId,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('host-programme-guests-add')));
    expect(added, 1);
    final group = plannerGuests.groups.first;
    final row = find.byKey(ValueKey('host-programme-group-${group.groupId}'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    expect(opened, group.groupId);
    await tester.ensureVisible(find.text('New group'));
    await tester.tap(find.text('New group'));
    expect(opened, isNull);
  });

  testWidgets('people who share a last name are offered as a household', (
    tester,
  ) async {
    HostProgramHouseholdSuggestion? suggested;
    var asked = 0;
    await pumpPlannerBody(
      tester,
      HostProgramGuestsBody(
        state: plannerLooseGuests,
        layout: HostProgramGuestLayout.households,
        onLayout: (_) {},
        filter: HostProgramGuestFilter.all,
        onFilter: (_) {},
        onOpenHousehold: (_) {},
        onRetry: () {},
        onNewHousehold: (value) {
          asked++;
          suggested = value;
        },
      ),
    );
    expect(find.text('Mehra family'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('host-program-suggestion-neha')),
    );
    expect(suggested?.lastName, 'Mehra');
    expect(
      [for (final guest in suggested!.guests) guest.guestId],
      ['neha', 'raj'],
    );
    await tester.tap(find.text('New household'));
    expect(asked, 2);
    expect(suggested, isNull);
  });

  testWidgets('travel shows what needs the planner', (tester) async {
    HostProgramTravelLink? link;
    await pumpPlannerBody(
      tester,
      HostProgramTravelBody(
        state: plannerTravel,
        onLink: (value) => link = value,
        onOpenPickup: (_) {},
        onOpenHotel: (_) {},
        onOpenArrival: (_) {},
        onOpenDay: (_) {},
        onOpenDepartureDay: (_) {},
        onOpenVendor: (_) {},
        onOpenDesk: () {},
        onRetry: () {},
      ),
    );
    expect(find.text('Kunal Sharma'), findsOneWidget);
    expect(find.text('AI 473 diverted'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('host-programme-rooms')),
    );
    await tester.tap(find.byKey(const ValueKey('host-programme-rooms')));
    expect(link, HostProgramTravelLink.rooms);
  });

  testWidgets('rooms place the selected guest in a free room', (tester) async {
    String? placed;
    var suggested = 0;
    await pumpPlannerBody(
      tester,
      HostProgramRoomsBody(
        state: plannerRooms,
        selectedGuestId: 'priya',
        onBack: () {},
        onHotel: (_) {},
        onSelectGuest: (_) {},
        onPlace: (block) => placed = block.roomBlockId,
        onSuggestAll: () => suggested++,
        onHotelDetails: () {},
        onOpenGuest: (_) {},
        onRetry: () {},
      ),
      size: plannerDesktop,
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-programme-free-ground')),
        matching: find.text('Place here'),
      ),
    );
    expect(placed, 'ground');
    await tester.tap(find.text('Place them'));
    expect(suggested, 1);
  });

  testWidgets('a phone leaves a guest it was finding a room for', (
    tester,
  ) async {
    final picked = <ProgramUnplacedGuest?>[];
    await pumpPlannerBody(
      tester,
      HostProgramRoomsBody(
        state: plannerRooms,
        selectedGuestId: 'priya',
        onBack: () {},
        onHotel: (_) {},
        onSelectGuest: picked.add,
        onPlace: (_) {},
        onSuggestAll: () {},
        onHotelDetails: () {},
        onOpenGuest: (_) {},
        onRetry: () {},
        notPlaced: const [
          (
            guestId: 'priya',
            name: 'Priya Shah',
            roomBlockId: 'ground',
            message: 'Not saved',
          ),
        ],
      ),
    );
    expect(find.text('Not saved'), findsOneWidget);
    await tester.tap(findByTooltip('Rooms'));
    expect(picked, [null]);
  });

  testWidgets('trips filter to the ones that need a look', (tester) async {
    HostProgramTripFilter? filter;
    await pumpPlannerBody(
      tester,
      HostProgramTripsBody(
        state: plannerTripsReport,
        now: plannerNow,
        filter: const HostProgramTripFilter.needsLook(),
        onFilter: (value) => filter = value,
        onOpenTrip: (_) {},
        onRetry: () {},
      ),
      size: plannerDesktop,
    );
    expect(
      find.byKey(const ValueKey('host-programme-trip-T-045')),
      findsOneWidget,
    );
    // It arrived, and one that doesn't count needs nobody.
    for (final trip in ['T-041', 'T-043']) {
      expect(find.byKey(ValueKey('host-programme-trip-$trip')), findsNothing);
    }
    await tester.tap(find.widgetWithText(CatchChip, 'Salt Air Cabs'));
    expect(filter, const HostProgramTripFilter.vendor('Salt Air Cabs'));
  });
}
