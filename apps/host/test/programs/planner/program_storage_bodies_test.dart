import 'package:catch_host_app/programs/planner/program_id_tracker_body.dart';
import 'package:catch_host_app/programs/planner/program_photos_body.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_bill_models.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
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
    expect(find.textContaining('XXXX XXXX 4821'), findsOneWidget);
    expect(find.text('Passport and visa'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Missing 38'));
    expect(filtered, HostProgramIdFilter.missing);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-programme-id-accept')),
        matching: find.byType(InkWell),
      ),
    );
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
    expect(find.textContaining('Front desk'), findsOneWidget);
  });

  testWidgets('a decision that fails says so beside the ID', (tester) async {
    await pumpPlannerBody(
      tester,
      HostProgramIdTrackerBody(
        status: HostProgramStatus.ready,
        tracker: plannerIdTracker,
        filter: HostProgramIdFilter.all,
        selectedGuestId: 'kamla',
        onBack: () {},
        onHotel: (_) {},
        onFilter: (_) {},
        onSelect: (_) {},
        onDecide: (_, _) {},
        onSendToHotels: null,
        onRemind: () {},
        onRetry: () {},
        notDecided: const [
          (guestId: 'kamla', name: 'Kamla Mehra', message: 'Not saved'),
        ],
      ),
      size: plannerDesktop,
    );
    expect(find.text('Not saved'), findsOneWidget);
    expect(find.text('Pick one hotel first.'), findsOneWidget);
  });

  testWidgets(
    'on a phone an open ID goes back to the list, and a decision that '
    'failed says so above its buttons',
    (tester) async {
      final opened = <ProgramIdTrackerRow?>[];
      await pumpPlannerBody(
        tester,
        HostProgramIdTrackerBody(
          status: HostProgramStatus.ready,
          tracker: plannerIdTracker,
          filter: HostProgramIdFilter.all,
          selectedGuestId: 'kamla',
          notDecided: const [
            (guestId: 'kamla', name: 'Kamla Mehra', message: 'Not saved'),
          ],
          onBack: () {},
          onHotel: (_) {},
          onFilter: (_) {},
          onSelect: opened.add,
          onDecide: (_, _) {},
          onSendToHotels: null,
          onRemind: () {},
          onRetry: () {},
        ),
      );
      expect(
        tester.getRect(find.text('Not saved')).bottom,
        lessThan(
          tester
              .getRect(find.byKey(const ValueKey('host-programme-id-accept')))
              .top,
        ),
      );
      await tester.tap(find.byType(CatchTopBarBackAction));
      expect(opened, [null]);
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

  testWidgets('each line of a bill is there once, and a new one can be left', (
    tester,
  ) async {
    await _pumpPage(tester, plannerReconcileCapture());
    expect(
      find.text('Lantern Lane Travels · invoice 2026-118'),
      findsOneWidget,
    );
    for (final line in plannerVendorBill.bill!.lines) {
      expect(_key('host-bill-${line.lineId}'), findsOneWidget);
    }
    expect(find.text('The 3 trips to question'), findsOneWidget);
    // A trip that was found is called one; a number nobody knows is not.
    expect(find.text('Trip Jc53pTv8'), findsOneWidget);
    expect(find.text('Kd94qUw2'), findsOneWidget);
    expect(find.text('Send the 3 questions'), findsOneWidget);

    await _tap(tester, _key('host-bill-new'));
    expect(_key('host-bill-approve'), findsNothing);
    await _tap(tester, _key('host-bill-cancel'));
    expect(_key('host-bill-approve'), findsOneWidget);
  });

  testWidgets('a bill with no lines says so at the field', (tester) async {
    await _pumpPage(tester, plannerReconcileCapture());
    await _tap(tester, _key('host-bill-new'));
    await _tap(tester, _key('host-bill-check'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 20));
    expect(
      find.descendant(
        of: _key('host-bill-lines'),
        matching: find.text('Paste at least one line with an amount.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('approving that fails says so over the buttons', (tester) async {
    await _pumpPage(tester, plannerReconcileCapture());
    await _tap(tester, _key('host-bill-approve'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 20));
    expect(
      find.descendant(
        of: find.byType(CatchDock),
        matching: find.textContaining('That wasn’t saved.'),
      ),
      findsOneWidget,
    );
  });

  test('a bill shows the part of a rupee a check found', () {
    expect(hostProgramMoney(200000, 'INR'), '₹2,000');
    expect(hostProgramMoney(199950, 'INR'), '₹1,999.50');
  });

  testWidgets('a chip opens an album, and the albums stay while it loads', (
    tester,
  ) async {
    String? album = 'none';
    Widget body(HostProgramStatus status, String? open) =>
        HostProgramPhotosBody(
          status: status,
          albums: plannerPhotos.albums,
          functionId: open,
          photos: plannerPhotos.photos,
          onAlbum: (value) => album = value,
          onRetry: () {},
        );
    await pumpPlannerBody(tester, body(HostProgramStatus.ready, null));
    expect(find.text('214'), findsOneWidget);
    await tester.ensureVisible(_key('host-photo-album-sangeet'));
    await tester.tap(_key('host-photo-album-sangeet'));
    expect(album, 'sangeet');

    await pumpPlannerBody(tester, body(HostProgramStatus.loading, 'sangeet'));
    await tester.ensureVisible(_key('host-photo-album-all'));
    await tester.tap(_key('host-photo-album-all'));
    expect(album, isNull);
  });
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await pumpFeatureUi(tester);
}

/// Opens a whole page on a phone, with the planner's sample reads.
Future<void> _pumpPage(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: plannerCaptureOverrides(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: page,
      ),
    ),
  );
  await pumpFeatureUi(tester);
}
