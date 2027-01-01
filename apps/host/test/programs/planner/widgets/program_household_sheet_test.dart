import 'dart:async';

import 'package:catch_host_app/programs/planner/widgets/program_household_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/programs/planner_fixtures.dart';
import '../planner_test_pump.dart';

void main() {
  Future<List<HostProgramHouseholdDraft?>> open(
    WidgetTester tester, {
    ProgramHouseholdRow? household,
    List<String> members = const [],
    Future<String?> Function(HostProgramHouseholdDraft draft)? onSave,
  }) async {
    tester.view.physicalSize = plannerPhone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saved = <HostProgramHouseholdDraft?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: Builder(
            builder: (context) => CatchButton(
              label: 'Open',
              onPressed: () async => saved.add(
                await showCatchBottomSheet<HostProgramHouseholdDraft>(
                  context: context,
                  builder: (_) => HostProgramHouseholdSheet(
                    guests: plannerGuests.guests,
                    households: plannerGuests.households,
                    household: household,
                    memberGuestIds: members,
                    onSave: onSave ?? (_) async => null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
    return saved;
  }

  Finder key(String name) => find.byKey(ValueKey('host-program-$name'));
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await pumpFeatureUi(tester);
  }

  Future<void> name(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: key('household-name'),
        matching: find.byType(TextField),
      ),
      text,
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('a new household needs a name and someone in it', (tester) async {
    final saved = await open(tester);
    final save = key('household-save');
    expect(tester.widget<CatchButton>(save).onPressed, isNull);
    await name(tester, 'Cousins');
    expect(tester.widget<CatchButton>(save).onPressed, isNull);

    // Raj has no phone, so Neha is offered the link.
    await tap(tester, key('household-member-raj'));
    await tap(tester, key('household-member-neha'));
    expect(find.text('Now in The Mehra family'), findsWidgets);
    await tap(tester, save);
    expect(saved.single!.label, 'Cousins');
    expect(saved.single!.memberGuestIds, ['neha', 'raj']);
    expect(saved.single!.contactGuestId, 'neha');
  });

  testWidgets('a save that failed stays open with what was typed, and can '
      'be tried again', (tester) async {
    var writes = 0;
    final saved = await open(
      tester,
      members: const ['raj'],
      onSave: (_) async => writes++ == 0 ? 'That wasn’t saved.' : null,
    );
    await name(tester, 'Cousins');
    await tap(tester, key('household-save'));
    expect(find.text('That wasn’t saved.'), findsOneWidget);
    expect(find.text('Cousins'), findsOneWidget);
    expect(saved, isEmpty);

    await tap(tester, key('household-save'));
    expect(saved.single!.label, 'Cousins');
    expect(writes, 2);
  });

  testWidgets('a sheet swiped away while it saves leaves the page under it '
      'open', (tester) async {
    final write = Completer<String?>();
    final saved = await open(
      tester,
      members: const ['raj'],
      onSave: (_) => write.future,
    );
    await name(tester, 'Cousins');
    await tester.ensureVisible(key('household-save'));
    await tester.tap(key('household-save'));
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await pumpFeatureUi(tester);
    write.complete(null);
    await pumpFeatureUi(tester);
    expect(find.text('Open'), findsOneWidget);
    expect(saved, [null]);
  });

  testWidgets('a household keeps a contact the app cannot name', (
    tester,
  ) async {
    final saved = await open(tester, household: plannerGuests.households.first);
    expect(find.text('Choose a person'), findsOneWidget);
    await name(tester, 'The Mehras');
    await tap(tester, key('household-save'));
    expect(saved.single!.label, 'The Mehras');
    expect(saved.single!.contactGuestId, isNull);
  });

  testWidgets('a contact taken out hands the link to another member', (
    tester,
  ) async {
    const kapoor = ProgramHouseholdRow(
      householdId: 'kapoor',
      label: 'The Kapoor family',
      memberGuestIds: ['vikram', 'anita', 'dev'],
      contactGuestId: 'vikram',
      revision: 3,
    );
    final saved = await open(tester, household: kapoor);
    await tap(tester, key('household-member-vikram'));
    await tap(tester, key('household-save'));
    expect(saved.single!.memberGuestIds, ['anita', 'dev']);
    expect(saved.single!.contactGuestId, 'anita');
  });

  testWidgets('a household shows its own people, and search finds others', (
    tester,
  ) async {
    final mehra = plannerGuests.households.first;
    final other = plannerGuests.guests.firstWhere(
      (guest) => !mehra.memberGuestIds.contains(guest.guestId),
    );
    await open(tester, household: mehra);
    final rows = find.byType(CatchPersonRow);
    expect(rows, findsNWidgets(mehra.memberGuestIds.length));
    expect(find.textContaining('Search to find them.'), findsOneWidget);
    final search = find.descendant(
      of: key('household-search'),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, other.displayName);
    await pumpFeatureUi(tester);
    await tap(tester, key('household-member-${other.guestId}'));
    await tester.enterText(search, '');
    await pumpFeatureUi(tester);
    expect(rows, findsNWidgets(mehra.memberGuestIds.length + 1));
  });

  testWidgets('search finds one guest among many', (tester) async {
    await open(tester);
    await tester.enterText(
      find.descendant(
        of: key('household-search'),
        matching: find.byType(TextField),
      ),
      'meera',
    );
    await pumpFeatureUi(tester);
    expect(key('household-member-meera'), findsOneWidget);
    expect(key('household-member-neha'), findsNothing);
  });
}
