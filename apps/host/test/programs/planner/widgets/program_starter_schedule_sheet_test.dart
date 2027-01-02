import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_starter_schedule_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/programs/planner_fixtures.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('adds the functions left on, then only what did not go in', (
    tester,
  ) async {
    List<HostProgramFunctionDraft>? drafts;
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: Builder(
            builder: (context) => CatchScreen(
              body: CatchButton(
                label: 'Open',
                onPressed: () => showCatchBottomSheet<void>(
                  context: context,
                  builder: (_) => HostProgramStarterScheduleSheet(
                    program: plannerState.program!,
                    onAdd: (chosen, {required wentIn}) async {
                      drafts = chosen;
                      if (chosen.length < 4) return null;
                      wentIn(3);
                      return 'Three are in.';
                    },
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
    final add = find.byKey(const ValueKey('host-programme-starter-add'));

    await tester.tap(add);
    await pumpFeatureUi(tester);
    expect(drafts, isNull, reason: 'Add waits for a venue');

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-programme-starter-venue')),
        matching: find.byType(EditableText),
      ),
      ' Lakeview Haveli ',
    );
    await tester.tap(
      find.byKey(const ValueKey('host-programme-starter-haldi')),
    );
    await tester.pump();
    expect(find.text('Add 4 functions'), findsOneWidget);
    await tester.tap(add);
    await pumpFeatureUi(tester);

    expect(
      [for (final draft in drafts!) draft.name],
      ['Mehendi', 'Sangeet', 'Ceremony', 'Reception'],
    );
    expect({for (final draft in drafts!) draft.venue}, {'Lakeview Haveli'});
    expect(drafts!.first.startsAt, DateTime(2026, 12, 12, 11));
    expect(drafts!.first.details.dressCode, 'Festive ethnic');
    expect(drafts!.first.details.instructions, isNull);

    expect(find.text('Three are in.'), findsOneWidget);
    await tester.tap(find.text('Add 1 function'));
    await pumpFeatureUi(tester);
    expect(drafts!.single.name, 'Reception');
    expect(find.byType(HostProgramStarterScheduleSheet), findsNothing);
  });
}
