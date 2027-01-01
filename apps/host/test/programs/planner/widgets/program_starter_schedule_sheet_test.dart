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

  testWidgets('adds the functions left on, all at the named venue', (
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
                onPressed: () async => drafts =
                    await showCatchBottomSheet<List<HostProgramFunctionDraft>>(
                      context: context,
                      builder: (_) => HostProgramStarterScheduleSheet(
                        program: plannerState.program!,
                        onAdd: (drafts) async =>
                            (added: drafts.length, error: null),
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
      ['Mehndi', 'Sangeet', 'Ceremony', 'Reception'],
    );
    expect({for (final draft in drafts!) draft.venue}, {'Lakeview Haveli'});
    expect(drafts!.first.startsAt, DateTime(2026, 12, 12, 11));
    expect(drafts!.first.details.dressCode, 'Festive ethnic');
    expect(drafts!.first.details.instructions, isNull);
  });
}
