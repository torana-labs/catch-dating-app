import 'package:catch_host_app/programs/planner/program_id_tracker_body.dart';
import 'package:catch_host_app/programs/planner/program_photos_body.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_bill_models.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/programs/planner_storage_fixtures.dart';
import 'planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  test('the ID tracker parses rows, counts and hotels', () {
    expect(plannerIdTracker.staying, 286);
    expect(plannerIdTracker.hotels.map((h) => h.name), [
      'Lakeview Haveli',
      'Lakeshore Palace',
    ]);
    final james = plannerIdTracker.rows.firstWhere(
      (row) => row.guestId == 'james',
    );
    expect(james.isPassport, isTrue);
    expect(james.status, ProgramGuestIdStatus.submitted);
    expect(
      plannerIdTracker.rows.where(HostProgramIdFilter.missing.matches),
      hasLength(1),
    );
    expect(
      () => ProgramIdTracker.fromCallableData({'programId': 'p'}),
      throwsFormatException,
    );
  });

  testWidgets('the tracker filters, selects and decides', (tester) async {
    HostProgramIdFilter? filtered;
    ProgramGuestIdDecision? decided;
    var sent = false;
    Widget body(String? selected) => HostProgramIdTrackerBody(
      status: HostProgramStatus.ready,
      tracker: plannerIdTracker,
      filter: HostProgramIdFilter.all,
      selectedGuestId: selected,
      onBack: () {},
      onHotel: (_) {},
      onFilter: (value) => filtered = value,
      onSelect: (_) {},
      onDecide: (_, decision) => decided = decision,
      onSendToHotels: () => sent = true,
      onRemind: () {},
      onRetry: () {},
    );
    await pumpPlannerBody(tester, body('kamla'), size: plannerDesktop);
    expect(find.text('IDs for the hotels'), findsOneWidget);
    expect(find.text('Remind the 38 missing'), findsOneWidget);
    expect(find.text('XXXX XXXX 4821'), findsOneWidget);
    expect(find.text('Passport and visa'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Missing 38'));
    expect(filtered, HostProgramIdFilter.missing);
    await tester.tap(find.byKey(const ValueKey('host-programme-id-accept')));
    expect(decided, ProgramGuestIdDecision.accept);
    expect(
      find.byKey(const ValueKey('host-programme-id-failed')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('host-programme-ids-send')));
    expect(sent, isTrue);

    // An accepted ID cannot be decided again; the hotel's look is listed.
    await pumpPlannerBody(tester, body('rajiv'), size: plannerDesktop);
    expect(
      find.byKey(const ValueKey('host-programme-id-accept')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('host-programme-id-ask')), findsNothing);
    expect(find.text('Front desk'), findsOneWidget);
  });

  testWidgets(
    'on a phone an open ID goes back to the list, and a decision that '
    'failed says so above its buttons',
    (tester) async {
      ProgramIdTrackerRow? tapped;
      await pumpPlannerBody(
        tester,
        HostProgramIdTrackerBody(
          status: HostProgramStatus.ready,
          tracker: plannerIdTracker,
          filter: HostProgramIdFilter.all,
          selectedGuestId: 'kamla',
          failed: const {'kamla': 'Kamla'},
          onBack: () {},
          onHotel: (_) {},
          onFilter: (_) {},
          onSelect: (row) => tapped = row,
          onDecide: (_, _) {},
          onSendToHotels: null,
          onRemind: () {},
          onRetry: () {},
        ),
      );
      expect(
        tester
            .getRect(find.byKey(const ValueKey('host-programme-id-failed')))
            .bottom,
        lessThan(
          tester
              .getRect(find.byKey(const ValueKey('host-programme-id-accept')))
              .top,
        ),
      );
      await tester.tap(find.byType(CatchTopBarBackAction));
      expect(tapped?.guestId, 'kamla');
    },
  );

  test('pasted bill lines parse the reference and the rupee amount', () {
    final lines = ProgramBillLineInput.parse(
      'T-041 · Airport, 2,000\nno amount here\nT-042\t₹1800.50\n'
      'T-043, Airport, 1200\n',
    );
    expect(lines.map((line) => line.reference), [
      'T-041 · Airport',
      'T-042',
      'T-043, Airport',
    ]);
    expect(lines.first.billedMinor, 200000);
    expect(lines[1].billedMinor, 180050);
    expect(plannerVendorBill.bill!.toQuestion, hasLength(3));
  });

  testWidgets('the bill lists the lines to question and approves', (
    tester,
  ) async {
    final invoice = TextEditingController();
    final pasted = TextEditingController();
    final note = TextEditingController();
    addTearDown(invoice.dispose);
    addTearDown(pasted.dispose);
    addTearDown(note.dispose);
    var approved = false;
    var newBill = false;
    Widget body({required bool editing}) => HostProgramReconcileBody(
      status: HostProgramStatus.ready,
      view: plannerVendorBill,
      editing: editing,
      invoiceController: invoice,
      linesController: pasted,
      noteController: note,
      onCheck: () {},
      onNewBill: () => newBill = true,
      onQuestion: () {},
      onApprove: () => approved = true,
      onRetry: () {},
    );
    await pumpPlannerBody(tester, body(editing: false), size: plannerDesktop);
    expect(
      find.text('Lantern Lane Travels · invoice 2026-118'),
      findsOneWidget,
    );
    expect(find.text('The 3 trips to question'), findsOneWidget);
    expect(find.text('Send the 3 questions'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-bill-approve')));
    expect(approved, isTrue);
    await tester.tap(find.byKey(const ValueKey('host-bill-new')));
    expect(newBill, isTrue);

    await pumpPlannerBody(tester, body(editing: true), size: plannerDesktop);
    expect(find.text('Check the bill'), findsOneWidget);
  });

  test('a bill shows the part of a rupee a check found', () {
    expect(hostProgramMoney(200000, 'INR'), '₹2,000');
    expect(hostProgramMoney(199950, 'INR'), '₹1,999.50');
  });

  testWidgets('photos show one tile per album and add from the phone', (
    tester,
  ) async {
    String? album = 'none';
    var added = 0;
    await pumpPlannerBody(
      tester,
      HostProgramPhotosBody(
        status: HostProgramStatus.ready,
        photos: plannerPhotos,
        now: DateTime(2026, 10, 28, 10),
        onAlbum: (value) => album = value,
        onAdd: () => added++,
        onRetry: () {},
      ),
    );
    expect(find.text('214 photos'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-photo-album-sangeet')));
    expect(album, 'sangeet');
    await tester.tap(find.text('Add photos'));
    await tester.tap(find.text('Add'));
    expect(added, 2);
  });
}
