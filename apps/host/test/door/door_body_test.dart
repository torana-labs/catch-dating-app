import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_body.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/programs/staff/staff_event_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/door/door_fixtures.dart';

class _Calls {
  final filters = <DoorFilter>[];
  final searches = <String>[];
  final actions = <HostDoorGuest>[];
  int scans = 0;
  int retries = 0;
  int reloads = 0;
  int hides = 0;
  final opened = <HostDoorGuest>[];
  int discards = 0;
}

Future<_Calls> _pump(
  WidgetTester tester,
  DoorState state, {
  Size size = const Size(390, 1400),
  DoorAccess access = const DoorAccess(),
  DoorFailure? failure,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        theme: CatchThemeMode.night,
        child: CatchScreen(
          body: DoorBody(
            state: state,
            onFilter: calls.filters.add,
            onSearch: calls.searches.add,
            onGuestAction: calls.actions.add,
            onOpenGuest: access.checkIn ? calls.opened.add : null,
            onHideDone: () => calls.hides++,
            onScan: () => calls.scans++,
            onRetrySync: () => calls.retries++,
            onRetryReads: () => calls.reloads++,
            onDiscardRefused: () => calls.discards++,
            access: access,
            failure: failure,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return calls;
}

void main() {
  testWidgets('arriving shows the headline, how many are on each list and '
      'the guests still to come', (tester) async {
    final calls = await _pump(tester, doorBoardState());

    expect(find.text('2 of 6 in'), findsOneWidget);
    for (final (label, count) in [
      ('Arriving', '4'),
      ('In', '2'),
      ('Waitlist', '1'),
      ('Asked', '2'),
    ]) {
      expect(find.bySemanticsLabel('$label $count'), findsOneWidget);
    }
    // The numbers count who asked and who waits.
    expect(find.textContaining('asked to join'), findsNothing);
    expect(find.text('Dev Patel'), findsOneWidget);
    expect(find.text('paid ₹998'), findsOneWidget);
    expect(find.text('5 events with you'), findsOneWidget);
    expect(find.text('New'), findsNWidgets(2));
    expect(find.text('Check in'), findsNWidgets(4));
    expect(find.text('Aanya Sharma'), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('door-guest-dp')),
        matching: find.text('Check in'),
      ),
    );
    expect(calls.actions.single.attendeeId, 'dp');
    // Scanning is the button in the dock.
    expect(find.byKey(const ValueKey<String>('door-scan')), findsNothing);
    await tester.ensureVisible(find.text('Asked'));
    await tester.pump();
    await tester.tap(find.text('Asked'));
    expect(calls.filters, [DoorFilter.asked]);
  });

  testWidgets('the door names who else is on it, and nothing when alone', (
    tester,
  ) async {
    await _pump(tester, doorBoardState(team: const ['Kabir', 'Priya']));
    expect(find.text('On the door with you: Kabir, Priya'), findsOneWidget);

    await _pump(tester, doorBoardState());
    expect(find.byKey(const ValueKey<String>('door-team')), findsNothing);
  });

  testWidgets('in shows who came in, and a guest opens', (tester) async {
    final calls = await _pump(
      tester,
      doorBoardState(filter: DoorFilter.checkedIn),
    );

    expect(find.text('Kabir Rao'), findsOneWidget);
    expect(find.text('Aanya Sharma'), findsOneWidget);
    // Undo is on the guest, where a hurried tap does not reach it.
    expect(find.text('Undo'), findsNothing);
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Dev Patel'), findsNothing);
    await tester.tap(find.text('Kabir Rao'));
    expect(calls.opened.single.name, 'Kabir Rao');
  });

  testWidgets('a guest just checked in keeps their row, without a button', (
    tester,
  ) async {
    final board = doorBoardState();
    final calls = await _pump(
      tester,
      DoorState(
        status: board.status,
        event: board.event,
        guests: [
          for (final guest in board.guests)
            if (guest.attendeeId == 'dp')
              HostDoorGuest(
                attendeeId: guest.attendeeId,
                name: guest.name,
                status: HostDoorGuestStatus.checkedIn,
                keptUnder: HostDoorGuestStatus.arriving,
              )
            else
              guest,
        ],
      ),
    );
    final row = find.byKey(const ValueKey<String>('door-guest-dp'));
    expect(
      find.descendant(of: row, matching: find.text('In just now')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('Check in')),
      findsNothing,
    );
    expect(find.text('3 of 6 in'), findsOneWidget);
    await tester.tap(find.text('Hide 1 done'));
    expect(calls.hides, 1);
  });

  testWidgets('someone let in who still has to pay is not called arriving', (
    tester,
  ) async {
    await _pump(
      tester,
      const DoorState(
        status: DoorStatus.content,
        filter: DoorFilter.asked,
        guests: [
          HostDoorGuest(
            attendeeId: 'zm',
            name: 'Zoya Merchant',
            status: HostDoorGuestStatus.waitlist,
            keptUnder: HostDoorGuestStatus.asked,
          ),
        ],
      ),
    );
    final row = find.byKey(const ValueKey<String>('door-guest-zm'));
    Finder inRow(String text) =>
        find.descendant(of: row, matching: find.text(text));
    expect(inRow('Waitlist'), findsOneWidget);
    expect(inRow('Arriving'), findsNothing);
    expect(inRow('Offer'), findsNothing);
  });

  testWidgets('a check-in that failed says so over that guest, and anything '
      'else over the list', (tester) async {
    final error = StateError('offline');
    final banner = find.byKey(const ValueKey<String>('door-failure'));
    final row = find.byKey(const ValueKey<String>('door-guest-rk'));
    await _pump(
      tester,
      doorBoardState(),
      failure: (error: error, attendeeId: 'rk', title: null),
    );
    final before = find.byKey(const ValueKey<String>('door-guest-dp'));
    expect(
      tester.getRect(banner).top,
      greaterThanOrEqualTo(tester.getRect(before).bottom),
    );
    expect(
      tester.getRect(banner).bottom,
      lessThanOrEqualTo(tester.getRect(row).top),
    );

    await _pump(
      tester,
      doorBoardState(),
      failure: (error: error, attendeeId: null, title: null),
    );
    expect(
      tester.getRect(banner).bottom,
      lessThanOrEqualTo(tester.getRect(before).top),
    );

    // Away from their row, it says who it is about.
    await _pump(
      tester,
      doorBoardState(filter: DoorFilter.checkedIn),
      failure: (error: error, attendeeId: 'rk', title: null),
    );
    expect(
      find.descendant(of: banner, matching: find.text('Rhea Kapoor')),
      findsOneWidget,
    );
  });

  testWidgets('asked shows Let in and waitlist shows Offer', (tester) async {
    final calls = await _pump(tester, doorBoardState(filter: DoorFilter.asked));

    expect(find.text('Zoya Merchant'), findsOneWidget);
    expect(find.text('Let in'), findsNWidgets(2));
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('door-guest-zm')),
        matching: find.text('Let in'),
      ),
    );
    expect(calls.actions.single.userId, 'u-zm');

    await _pump(tester, doorBoardState(filter: DoorFilter.waitlist));
    expect(find.text('Nikhil Rao'), findsOneWidget);
    expect(find.text('First on the waitlist'), findsOneWidget);
    expect(find.text('Offer'), findsOneWidget);
  });

  testWidgets('a filter with nobody, or a search with no match, says so', (
    tester,
  ) async {
    await _pump(tester, doorBoardState(query: 'zzz'));

    expect(find.text('Nobody matches that name.'), findsOneWidget);
    expect(find.text('Dev Patel'), findsNothing);
  });

  const inside = HostDoorGuest(
    attendeeId: 'a',
    name: 'Dev Patel',
    status: HostDoorGuestStatus.checkedIn,
  );
  const coming = HostDoorGuest(
    attendeeId: 'b',
    name: 'Zoya Merchant',
    status: HostDoorGuestStatus.arriving,
  );
  testWidgets('a door with nobody booked says so, with no zeros', (
    tester,
  ) async {
    await _pump(tester, const DoorState(status: DoorStatus.content));

    expect(find.text('Nobody has booked yet'), findsOneWidget);
    expect(find.text('0 of 0 in'), findsNothing);
    expect(find.byKey(const ValueKey<String>('door-search')), findsNothing);
  });

  for (final (filter, guests, text) in [
    (DoorFilter.arriving, [inside], 'Everyone is here.'),
    (DoorFilter.checkedIn, [coming], 'Nobody is here yet.'),
    (DoorFilter.waitlist, [inside], 'Nobody is waiting.'),
    (DoorFilter.asked, [inside], 'Nobody has asked.'),
  ]) {
    testWidgets('an empty list says "$text"', (tester) async {
      await _pump(
        tester,
        DoorState(status: DoorStatus.content, filter: filter, guests: guests),
      );

      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('refused changes show the notice with retry and drop', (
    tester,
  ) async {
    final calls = await _pump(tester, doorBoardState(needsReview: 2));

    expect(find.text('2 changes weren’t saved'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.tap(find.text('Leave it'));
    expect(calls.retries, 1);
    expect(calls.discards, 1);
  });

  testWidgets('a landscape tablet puts the guests beside the scanner tile, '
      'and the latest arrival', (tester) async {
    final calls = await _pump(
      tester,
      doorBoardState(),
      size: const Size(1194, 834),
    );

    expect(
      tester.getTopLeft(find.text('Scanner')).dx,
      greaterThan(tester.getTopRight(find.text('Dev Patel')).dx),
    );
    expect(find.text('Kabir Rao is in'), findsOneWidget);
    expect(find.text('Dev Patel'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('door-scan')));
    expect(calls.scans, 1);
  });

  testWidgets('a guest list that did not load says so and tries again', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      DoorState(status: DoorStatus.error, error: StateError('offline')),
      size: const Size(1194, 834),
    );

    expect(find.text('The guest list didn’t load'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('door-search')), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(calls.reloads, 1);
  });

  testWidgets('loading draws the door shape', (tester) async {
    await _pump(tester, const DoorState.loading());

    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.byType(CatchSearchField), findsOneWidget);
    expect(find.byType(HostDoorGuestRow), findsNWidgets(7));
  });

  group('event staff', () {
    HostEventOperatorAccess staff(Set<HostEventOperatorPermission> extra) =>
        HostEventOperatorAccess(
          eventId: doorEventId,
          organizerId: 'org-1',
          title: 'Trivia night',
          startAt: doorNow,
          endAt: doorNow.add(const Duration(hours: 3)),
          eventStatus: 'active',
          actorRole: HostEventOperatorRole.operator,
          permissions: {HostEventOperatorPermission.viewRoster, ...extra},
          grantExpiresAt: DateTime(2026, 10, 28, 1),
        );

    testWidgets('a view-only grant shows the guests without actions or the '
        'scanner, and says who is at the door until when', (tester) async {
      final calls = await _pump(
        tester,
        doorBoardState(),
        access: doorAccessFor(staff(const {})),
      );

      expect(find.text('Dev Patel'), findsOneWidget);
      expect(find.text('Check in'), findsNothing);
      expect(find.byKey(const ValueKey<String>('door-scan')), findsNothing);
      expect(find.byKey(const ValueKey<String>('door-search')), findsOneWidget);
      expect(
        find.textContaining('You can see this list until'),
        findsOneWidget,
      );
      expect(calls.actions, isEmpty);
    });

    testWidgets('a check-in grant checks guests in and scans, but cannot let '
        'in or offer', (tester) async {
      final access = doorAccessFor(
        staff(const {HostEventOperatorPermission.setAttendance}),
      );
      await _pump(tester, doorBoardState(), access: access);

      expect(find.text('Check in'), findsNWidgets(4));
      expect(
        find.textContaining('You can check people in until'),
        findsOneWidget,
      );
      expect(access.manage, isFalse);
      expect(access.reviewClaims, isFalse);

      await _pump(
        tester,
        doorBoardState(filter: DoorFilter.asked),
        access: access,
      );
      expect(find.text('Zoya Merchant'), findsOneWidget);
      expect(find.text('Let in'), findsNothing);
    });

    testWidgets('a manager from the work list gets the whole door and no '
        'end time', (tester) async {
      final access = doorAccessFor(
        HostEventOperatorAccess(
          eventId: doorEventId,
          organizerId: 'org-1',
          title: 'Trivia night',
          startAt: doorNow,
          endAt: doorNow.add(const Duration(hours: 3)),
          eventStatus: 'active',
          actorRole: HostEventOperatorRole.manager,
          permissions: HostEventOperatorPermission.values.toSet(),
          grantExpiresAt: null,
        ),
      );
      await _pump(tester, doorBoardState(), access: access);

      expect(access.manage && access.checkIn && access.reviewClaims, isTrue);
      expect(find.byKey(const ValueKey<String>('door-access')), findsNothing);
      expect(find.text('Check in'), findsNWidgets(4));
    });

    testWidgets('the door a host opens from the event shows no access line', (
      tester,
    ) async {
      await _pump(tester, doorBoardState());

      expect(find.byKey(const ValueKey<String>('door-access')), findsNothing);
    });
  });
}
