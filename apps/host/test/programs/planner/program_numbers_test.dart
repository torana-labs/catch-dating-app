import 'package:catch_host_app/programs/planner/parts/program_reply_line.dart';
import 'package:catch_host_app/programs/planner/program_attendance_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_share_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/staff/staff_guests_body.dart';
import 'package:catch_host_app/programs/staff/staff_guests_state.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_fixtures.dart';
import 'planner_test_pump.dart';

ProgramFunctionAttendance _attendance(
  String id, {
  required int coming,
  required int came,
  int missed = 0,
  int walkIns = 0,
}) => ProgramFunctionAttendance(
  functionId: id,
  invitedGuests: coming,
  respondedGuests: coming,
  attendingGuests: coming,
  attendingHeads: coming,
  maybeGuests: 0,
  declinedGuests: 0,
  noResponseGuests: 0,
  checkedInGuests: came,
  checkedInHeads: came,
  noShowGuests: missed,
  expectedGuests: coming - missed,
  walkInGuests: walkIns,
  walkInHeads: walkIns,
  exceptions: const ProgramAttendanceExceptions(
    invitedNoResponseGuestIds: [],
    declinedCheckedInGuestIds: [],
    noShowGuestIds: [],
    walkInGuestIds: [],
  ),
);

Widget _report(
  List<ProgramFunctionAttendance> functions, {
  int came = 0,
  VoidCallback? onExport,
  VoidCallback? onArchive,
}) => HostProgramAttendanceBody(
  state: HostProgramReport(
    program: plannerState,
    value: ProgramAttendanceReport(
      programId: plannerProgramId,
      serverTime: DateTime(2026, 12, 14),
      accessExpiresAt: null,
      programGuests: 30,
      programInvitedGuests: 30,
      programAttendingGuests: 20,
      programCheckedInGuests: came,
      programNoShowGuests: 0,
      functions: functions,
    ),
  ),
  onExport: onExport ?? () {},
  onArchive: onArchive ?? () {},
  onRetry: () {},
);

ProgramWorkAccess _access() => ProgramWorkAccess(
  programId: plannerProgramId,
  organizerId: 'organizer',
  title: 'A wedding',
  kind: ProgramKind.wedding,
  timezone: 'Asia/Kolkata',
  status: ProgramStatus.active,
  actorRole: ProgramActorRole.manager,
  duties: const [],
  grantExpiresAt: null,
  capabilities: const {},
  pickupPoints: const [],
  hotels: const [],
  functions: [
    for (final function in plannerFunctions)
      ProgramFunction(
        functionId: function.functionId,
        name: function.name,
        startsAt: function.startsAt,
        endsAt: function.endsAt,
        checkInEnabled: true,
        status: ProgramFunctionStatus.scheduled,
        expectedCount: 0,
        checkedInCount: 0,
      ),
  ],
  vehicleClasses: const [],
);

ProgramFunctionCounts _counts({required int pending, required int maybe}) =>
    ProgramFunctionCounts(
      functionId: plannerFunctions[0].functionId,
      status: ProgramFunctionStatus.scheduled,
      invitedCount: 20,
      rsvpPending: pending,
      rsvpAttending: 15,
      rsvpDeclined: 0,
      rsvpMaybe: maybe,
      expectedHeads: 18,
      checkedInHeads: 0,
      noShowCount: 0,
    );

Widget _share({
  required int guests,
  List<ProgramFunctionCounts> counts = const [],
}) => HostProgramShareBody(
  state: HostProgramShareState(
    access: _access(),
    counts: ProgramStakeholderCounts(
      programId: plannerProgramId,
      serverTime: DateTime(2026, 12, 14, 9),
      accessExpiresAt: null,
      guestCount: guests,
      householdCount: guests,
      functions: counts,
      hotels: const [],
    ),
  ),
  onRetry: () {},
);

Widget _guests(
  ProgramGuestListPage page, {
  VoidCallback? onAdd,
  ValueChanged<ProgramGuestRow>? onEdit,
}) => StaffGuestsBody(
  state: StaffGuestsState.from(
    access: _access(),
    page: page,
    now: DateTime(2026, 12),
  ),
  onRetry: () {},
  onEditGuest: onEdit ?? (_) {},
  onShareLink: (_) {},
  onAddGuests: onAdd ?? () {},
  onEditGroup: (_) {},
);

void main() {
  setUpAll(loadCatchTestFonts);

  final first = plannerFunctions[0];
  final second = plannerFunctions[1];

  testWidgets('attendance says who came, and leaves zeros out', (tester) async {
    await pumpPlannerBody(
      tester,
      _report([
        _attendance(first.functionId, coming: 20, came: 17, missed: 3),
        // More people than said yes, because two were not on the list.
        _attendance(second.functionId, coming: 5, came: 7, walkIns: 2),
      ], came: 19),
    );
    expect(find.text('Guests who came'), findsOneWidget);
    expect(find.text('19'), findsOneWidget);
    expect(find.text('20 said yes · 3 didn’t come'), findsOneWidget);
    expect(find.text('5 said yes · 2 not on the list'), findsOneWidget);
    expect(find.text('7 came'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('before anyone checks in there are no numbers of who came', (
    tester,
  ) async {
    var exported = 0;
    await pumpPlannerBody(
      tester,
      _report([
        _attendance(first.functionId, coming: 20, came: 0),
      ], onExport: () => exported++),
    );
    expect(find.text('Guests who came'), findsNothing);
    expect(find.text('Nobody has checked in yet.'), findsOneWidget);
    expect(find.text('20 said yes'), findsOneWidget);
    expect(find.textContaining('0 came'), findsNothing);
    await tester.tap(find.text('Download'));
    expect(exported, 1);
  });

  testWidgets('a download that failed says why until the next try', (
    tester,
  ) async {
    await pumpPlannerBody(
      tester,
      HostProgramAttendanceBody(
        state: HostProgramReport(
          program: plannerState,
          value: hostProgramAttendanceSample,
        ),
        exportFailure: 'No connection',
        exporting: true,
        onExport: () {},
        onArchive: null,
        onRetry: () {},
      ),
    );
    expect(find.text('No connection'), findsOneWidget);
    // It is being tried again: the button keeps its word and turns.
    expect(find.text('Download'), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);
  });

  testWidgets('with no functions there is nothing to export, and the program '
      'can still be closed', (tester) async {
    var closed = 0;
    await pumpPlannerBody(tester, _report(const [], onArchive: () => closed++));
    expect(find.text('Nothing to count yet'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
    await tester.tap(find.text('Close'));
    expect(closed, 1);
  });

  testWidgets('shared numbers say only what there is', (tester) async {
    await pumpPlannerBody(
      tester,
      _share(guests: 20, counts: [_counts(pending: 0, maybe: 0)]),
    );
    expect(find.text('15 of 20 coming'), findsOneWidget);
    expect(find.text('Everyone has replied.'), findsOneWidget);
    expect(find.text('Still to hear from'), findsNothing);
    expect(
      find.text('Everyone who is coming, with the people they bring.'),
      findsOneWidget,
    );

    await pumpPlannerBody(
      tester,
      _share(guests: 20, counts: [_counts(pending: 4, maybe: 1)]),
    );
    expect(find.text('15 of 20 coming'), findsOneWidget);
    expect(find.text('1 maybe'), findsOneWidget);
    expect(find.text('Everyone has replied.'), findsNothing);
    expect(find.text('Still to hear from'), findsOneWidget);
    expect(find.text('4 people'), findsOneWidget);
  });

  testWidgets('shared numbers with no guests say so and nothing else', (
    tester,
  ) async {
    await pumpPlannerBody(tester, _share(guests: 0));
    expect(find.text('No guests yet'), findsOneWidget);
    expect(find.text('Everyone has replied.'), findsNothing);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('each guest reads in words what they answered', (tester) async {
    ProgramGuestRow? opened;
    await pumpPlannerBody(
      tester,
      _guests(plannerGuests, onEdit: (guest) => opened = guest),
    );
    final arjun = find.byKey(const ValueKey('staff-guests-guest-arjun'));
    // Only what is not a yes, and nothing about what he is not invited to.
    expect(
      find.descendant(of: arjun, matching: find.text('Not coming: Reception')),
      findsOneWidget,
    );
    final imran = find.byKey(const ValueKey('staff-guests-guest-imran'));
    expect(
      find.descendant(of: imran, matching: find.text('No reply')),
      findsOneWidget,
    );
    await tester.ensureVisible(arjun);
    await pumpFeatureUi(tester);
    await tester.tap(arjun);
    expect(opened?.guestId, 'arjun');
  });

  testWidgets('the staff guest list finds a name and who has not replied', (
    tester,
  ) async {
    await pumpPlannerBody(tester, _guests(plannerGuests));
    await tester.enterText(find.byType(TextField), 'tara');
    await pumpFeatureUi(tester);
    expect(find.text('Tara Singh'), findsOneWidget);
    expect(find.text('Arjun Singh'), findsNothing);
    expect(find.text('Imran Khan'), findsNothing);

    // A household's name finds everyone in it.
    await tester.enterText(find.byType(TextField), 'singh family');
    await pumpFeatureUi(tester);
    expect(find.text('Arjun Singh'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey('staff-guests-waiting')));
    await tester.pump();
    expect(find.text('Imran Khan'), findsOneWidget);
    expect(find.text('Arjun Singh'), findsNothing);
  });

  testWidgets('an empty staff guest list offers Add guests once', (
    tester,
  ) async {
    var added = 0;
    await pumpPlannerBody(
      tester,
      _guests(
        const ProgramGuestListPage(
          programId: plannerProgramId,
          guests: [],
          households: [],
          functionGuests: [],
          groups: [],
        ),
        onAdd: () => added++,
      ),
    );
    expect(find.text('No guests yet'), findsOneWidget);
    expect(find.text('Groups'), findsNothing);
    await tester.tap(find.text('Add guests'));
    expect(added, 1);
  });

  for (final layout in HostProgramGuestLayout.values) {
    testWidgets('the ${layout.name} list says each answer in words', (
      tester,
    ) async {
      await pumpPlannerBody(
        tester,
        HostProgramGuestsBody(
          state: plannerState,
          layout: layout,
          onLayout: (_) {},
          filter: HostProgramGuestFilter.all,
          onFilter: (_) {},
          onOpenHousehold: (_) {},
          onRetry: () {},
        ),
      );
      expect(find.textContaining(RegExp(r'^No reply\b')), findsWidgets);
      expect(
        find.textContaining(switch (layout) {
          HostProgramGuestLayout.people => 'Coming to all 5',
          // Everyone in it answered, and one of them said no.
          HostProgramGuestLayout.households => 'Some of them: Reception',
        }),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  }

  test('a household says no reply while anyone in it still owes one', () {
    final l10n = AppLocalizationsEn();
    final names = [for (final f in plannerState.functions) f.name];
    String line(String id) => programHouseholdReplyLine(
      l10n,
      names: names,
      cells: plannerState.household(id)!.cells,
    );
    // Two of the three Kapoors are coming; Dev has not said.
    expect(line('kapoor'), 'No reply: Mehendi');
    expect(line('khan'), 'No reply');
  });

  test('before there are functions nothing is said about answers', () {
    expect(
      programReplyLine(
        AppLocalizationsEn(),
        names: const [],
        replies: const [],
      ),
      isEmpty,
    );
  });

  test('a page about one household says every answer', () {
    expect(
      programReplyLine(
        AppLocalizationsEn(),
        names: const ['Mehendi', 'Haldi', 'Reception'],
        replies: const [
          HostProgramReply.coming,
          HostProgramReply.notInvited,
          HostProgramReply.declined,
        ],
        all: true,
      ),
      'Not coming: Reception · Coming: Mehendi · Not invited: Haldi',
    );
  });
}
