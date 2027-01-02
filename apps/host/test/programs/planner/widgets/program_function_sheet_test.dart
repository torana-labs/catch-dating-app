import 'package:catch_host_app/programs/planner/program_function_choices.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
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
    OrganizerFunctionDetail? function, {
    HostProgramVenuePicker? onPickVenue,
  }) async {
    HostProgramFunctionDraft? saved;
    tester.view.physicalSize = const Size(390, 1800);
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
                  builder: (_) => HostProgramFunctionSheet(
                    program: plannerState.program!,
                    function: function,
                    onPickVenue: onPickVenue,
                    onSave: (draft) async {
                      saved = draft;
                      return null;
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
    return () => saved;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-save')),
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('picking another program day moves the function', (tester) async {
    final saved = await open(
      tester,
      _function(DateTime(2026, 12, 12, 19), DateTime(2026, 12, 12, 23)),
    );
    await tester.tap(find.byKey(const ValueKey('host-programme-function-day')));
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(ValueKey<Object?>(DateTime(2026, 12, 14))));
    await pumpFeatureUi(tester);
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
    expect(find.text('1:45 AM'), findsOneWidget);
    expect(find.text('Sun 13 Dec'), findsOneWidget);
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

  Finder field(String name) =>
      find.byKey(ValueKey('host-programme-function-$name'));
  Future<void> choose(
    WidgetTester tester,
    HostProgramFunctionChoice choice,
  ) async {
    await tester.tap(field('choice'));
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(ValueKey<Object?>(choice)));
    await pumpFeatureUi(tester);
  }

  Future<void> type(WidgetTester tester, String name, String text) async {
    await tester.enterText(
      find.descendant(of: field(name), matching: find.byType(EditableText)),
      text,
    );
    await tester.pump();
  }

  testWidgets('a ready-made name brings its usual times', (tester) async {
    final saved = await open(tester, null);
    expect(field('name'), findsNothing);
    await choose(tester, HostProgramFunctionChoice.haldi);
    await tester.pump();
    await type(tester, 'venue', 'Lakeview Haveli');
    await save(tester);
    expect(saved()!.name, 'Haldi');
    expect(saved()!.startsAt, DateTime(2026, 12, 12, 10));
    expect(saved()!.endsAt, DateTime(2026, 12, 12, 12));
    expect(saved()!.details.checkInEnabled, isTrue);
    expect(saved()!.details.dressCode, isNull);
  });

  testWidgets('Something else takes a name of its own', (tester) async {
    final saved = await open(tester, null);
    await choose(tester, HostProgramFunctionChoice.sangeet);
    await tester.pump();
    await choose(tester, HostProgramFunctionChoice.other);
    await tester.pump();
    await type(tester, 'venue', 'Lakeview Haveli');
    await save(tester);
    expect(saved(), isNull, reason: 'Save waits for a name');
    await type(tester, 'name', 'Tilak');
    await save(tester);
    expect(saved()!.name, 'Tilak');
  });

  testWidgets('editing shows the name, and an emptied detail is cleared', (
    tester,
  ) async {
    final saved = await open(
      tester,
      OrganizerFunctionDetail(
        functionId: 'baraat',
        name: 'Baraat',
        startsAt: DateTime(2026, 12, 13, 17),
        endsAt: DateTime(2026, 12, 13, 18),
        venueName: 'Lakeview Haveli',
        status: ProgramFunctionStatus.scheduled,
        invitationMode: 'allGuests',
        checkInEnabled: false,
        dressCode: 'Turbans',
        instructions: 'Enter by the lake gate',
        revision: 3,
      ),
    );
    expect(find.text('Baraat'), findsOneWidget);
    await type(tester, 'wear', '');
    await tester.tap(field('check-in'));
    await tester.pump();
    await save(tester);
    expect(saved()!.name, 'Baraat');
    expect(saved()!.startsAt, DateTime(2026, 12, 13, 17));
    expect(saved()!.details.dressCode, isNull);
    expect(saved()!.details.instructions, 'Enter by the lake gate');
    expect(saved()!.details.checkInEnabled, isTrue);
  });

  testWidgets('a place from the map names the venue and can be removed', (
    tester,
  ) async {
    const pin = ProgramVenuePin(
      name: 'Lakeview Haveli',
      address: '12 Lake Road, Udaipur',
      latitude: 24.5,
      longitude: 73.7,
    );
    final saved = await open(
      tester,
      null,
      onPickVenue: ({current, label}) async => pin,
    );
    await choose(tester, HostProgramFunctionChoice.reception);
    await tester.tap(field('map'));
    await pumpFeatureUi(tester);
    expect(find.text('12 Lake Road, Udaipur'), findsOneWidget);
    await save(tester);
    expect(saved()!.venue, 'Lakeview Haveli');
    expect(saved()!.details.venuePin, same(pin));

    final again = await open(
      tester,
      null,
      onPickVenue: ({current, label}) async => pin,
    );
    await choose(tester, HostProgramFunctionChoice.reception);
    await tester.tap(field('map'));
    await pumpFeatureUi(tester);
    final words = AppLocalizationsEn();
    await tester.tap(
      find.byTooltip(
        words.coreCatchFieldTooltipClearValue1(
          value1: words.hostProgramFunctionMap,
        ),
      ),
    );
    await tester.pump();
    await save(tester);
    expect(again()!.venue, 'Lakeview Haveli');
    expect(again()!.details.venuePin, isNull);
  });

  testWidgets('the form scrolls on a small phone with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, null, onPickVenue: ({current, label}) async => null);
    tester.view.physicalSize = const Size(320, 640);
    await pumpFeatureUi(tester);
    await tester.scrollUntilVisible(
      field('check-in'),
      200,
      scrollable: find
          .ancestor(of: field('venue'), matching: find.byType(Scrollable))
          .first,
    );
    expect(tester.takeException(), isNull);
  });
}
