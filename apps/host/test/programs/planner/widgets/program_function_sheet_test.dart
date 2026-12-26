import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/programs/planner_fixtures.dart';

OrganizerFunctionDetail _function(DateTime startsAt, DateTime endsAt) =>
    OrganizerFunctionDetail(
      functionId: 'afterparty',
      name: 'After party',
      startsAt: startsAt,
      endsAt: endsAt,
      venueName: 'Lakeview Haveli',
      status: ProgramFunctionStatus.scheduled,
      invitationMode: 'allGuests',
      checkInEnabled: true,
      revision: 1,
    );

void main() {
  setUpAll(loadCatchTestFonts);

  Future<ValueGetter<HostProgramFunctionDraft?>> open(
    WidgetTester tester,
    OrganizerFunctionDetail? function,
  ) async {
    HostProgramFunctionDraft? saved;
    tester.view.physicalSize = const Size(390, 1200);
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
                onPressed: () async => saved =
                    await showCatchBottomSheet<HostProgramFunctionDraft>(
                      context: context,
                      builder: (_) => HostProgramFunctionSheet(
                        program: plannerState.program!,
                        function: function,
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
    return () => saved;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-save')),
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('a program day is a tile, and picking one moves the function', (
    tester,
  ) async {
    final saved = await open(
      tester,
      _function(DateTime(2026, 12, 12, 19), DateTime(2026, 12, 12, 23)),
    );
    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-day-12-14')),
    );
    await tester.pump();
    await save(tester);
    expect(saved()!.startsAt, DateTime(2026, 12, 14, 19));
    expect(saved()!.endsAt, DateTime(2026, 12, 14, 23));
  });

  testWidgets('an end past midnight names its day and saves the next one', (
    tester,
  ) async {
    final saved = await open(
      tester,
      _function(DateTime(2026, 12, 12, 21, 15), DateTime(2026, 12, 13, 1, 45)),
    );
    expect(find.text('9:15 PM'), findsOneWidget);
    expect(find.text('Sun 1:45 AM'), findsOneWidget);
    await save(tester);
    expect(saved()!.startsAt, DateTime(2026, 12, 12, 21, 15));
    expect(saved()!.endsAt, DateTime(2026, 12, 13, 1, 45));
  });

  testWidgets('a time before 6 AM is kept', (tester) async {
    final saved = await open(
      tester,
      _function(DateTime(2026, 12, 13, 4, 30), DateTime(2026, 12, 13, 7)),
    );
    await save(tester);
    expect(saved()!.startsAt, DateTime(2026, 12, 13, 4, 30));
  });

  testWidgets('Starts opens the time picker', (tester) async {
    await open(tester, null);
    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-starts')),
    );
    await pumpFeatureUi(tester);
    expect(
      find.byType(TimePickerDialog).evaluate().isNotEmpty ||
          find.byType(CatchWheelPickerSheet).evaluate().isNotEmpty,
      isTrue,
    );
  });
}
