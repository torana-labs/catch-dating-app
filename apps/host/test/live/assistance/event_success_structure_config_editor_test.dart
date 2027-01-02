import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_host_app/live/assistance/event_success_structure_config_editor.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('edits repeat policy and activity assignment goals', (
    tester,
  ) async {
    var value = const EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.pairs,
      unitSize: 2,
      rotationIntervalMinutes: 15,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) {
                return EventSuccessStructureConfigEditor(
                  value: value,
                  targetAttendeeCount: 12,
                  enabled: true,
                  onChanged: (next) {
                    setState(() => value = next);
                  },
                );
              },
            ),
          ),
        ),
      ),
    );

    const again = 'Meeting the same person again';
    expect(_picked(again, 'Avoid repeats'), findsOneWidget);
    await _pick(tester, again, 'Repeat once everyone has met');

    expect(
      value.rotationRepeatStrategy,
      EventSuccessRotationRepeatStrategy.allowWhenExhausted,
    );
    expect(_picked(again, 'Repeat once everyone has met'), findsOneWidget);

    await _pick(tester, 'Skill', 'Spread evenly');

    expect(value.balanceActivityAttributes, [
      EventSuccessActivityAssignmentAttribute.skillBand,
    ]);
    expect(value.clusterActivityAttributes, isEmpty);

    await _pick(tester, 'Skill', 'Keep similar together');

    expect(value.balanceActivityAttributes, isEmpty);
    expect(value.clusterActivityAttributes, [
      EventSuccessActivityAssignmentAttribute.skillBand,
    ]);
  });

  testWidgets('cover on an activity attribute has its own choice', (
    tester,
  ) async {
    var value = const EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.teams,
      unitSize: 8,
      balanceActivityAttributes: [
        EventSuccessActivityAssignmentAttribute.roleBand,
      ],
    );
    await _pumpEditor(tester, () => value, (next) => value = next);

    expect(_picked('Role', 'Spread evenly'), findsOneWidget);
    await _pick(tester, 'Role', 'A mix in every group');

    expect(value.coverActivityAttributes, [
      EventSuccessActivityAssignmentAttribute.roleBand,
    ]);
    expect(value.balanceActivityAttributes, isEmpty);

    await _pick(tester, 'Role', 'Doesn’t matter');
    expect(value.coverActivityAttributes, isEmpty);
  });

  testWidgets('gender and age band are offered to teams, off by default, '
      'with consent copy once chosen', (tester) async {
    var value = const EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.teams,
      unitSize: 5,
    );
    await _pumpEditor(tester, () => value, (next) => value = next);

    expect(_field('Gender (opt-in)'), findsOneWidget);
    expect(_field('Age band (opt-in)'), findsOneWidget);
    expect(
      value.objectiveFor(EventSuccessActivityAssignmentAttribute.gender),
      EventSuccessAttributeObjective.none,
    );
    expect(
      find.byKey(const ValueKey('eventSuccessSensitiveAttributeConsent')),
      findsNothing,
    );

    await _pick(tester, 'Gender (opt-in)', 'Spread evenly');

    expect(value.balanceActivityAttributes, [
      EventSuccessActivityAssignmentAttribute.gender,
    ]);
    expect(
      find.byKey(const ValueKey('eventSuccessSensitiveAttributeConsent')),
      findsOneWidget,
    );
  });

  testWidgets('pods do not offer gender or age band', (tester) async {
    var value = const EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.pods,
      unitSize: 4,
    );
    await _pumpEditor(tester, () => value, (next) => value = next);

    expect(_field('Pace'), findsOneWidget);
    expect(_field('Gender (opt-in)'), findsNothing);
    expect(_field('Age band (opt-in)'), findsNothing);
  });

  testWidgets('arrival groups show the unit default and save a choice', (
    tester,
  ) async {
    var value = const EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.tables,
      unitSize: 6,
    );
    await _pumpEditor(tester, () => value, (next) => value = next);

    expect(
      _picked('People who booked together', 'Keep together'),
      findsOneWidget,
    );
    expect(value.arrivalGroupPolicy, isNull);

    await _pick(tester, 'People who booked together', 'Split up');
    expect(value.arrivalGroupPolicy, EventSuccessArrivalGroupPolicy.spread);
  });

  testWidgets('whole-group flow hides irrelevant size and count controls', (
    tester,
  ) async {
    const value = EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.wholeGroup,
      unitSize: 22,
      unitCount: 1,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: EventSuccessStructureConfigEditor(
            sectionTitle: 'How the room is grouped',
            value: value,
            targetAttendeeCount: 22,
            enabled: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('How the room is grouped'), findsOneWidget);
    expect(find.byType(CatchChoiceRow), findsWidgets);
    expect(find.byType(CatchStepperField), findsNothing);
    expect(find.byKey(const ValueKey('structure.count')), findsNothing);
  });

  testWidgets('the number of tables is worked out until the host sets it', (
    tester,
  ) async {
    var value = const EventSuccessStructureConfig(
      unitKind: EventSuccessUnitKind.tables,
      unitSize: 6,
    );
    await _pumpEditor(tester, () => value, (next) => value = next);
    expect(find.byType(CatchStepperField), findsOneWidget);

    await tester.ensureVisible(find.text('Fixed'));
    await tester.tap(find.text('Fixed'));
    await tester.pump();
    expect(value.unitCount, 4);
    expect(find.byType(CatchStepperField), findsNWidgets(2));

    await tester.ensureVisible(find.text('Auto'));
    await tester.tap(find.text('Auto'));
    await tester.pump();
    expect(value.unitCount, isNull);
  });
}

Future<void> _pumpEditor(
  WidgetTester tester,
  EventSuccessStructureConfig Function() read,
  ValueChanged<EventSuccessStructureConfig> write,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) => EventSuccessStructureConfigEditor(
              value: read(),
              targetAttendeeCount: 24,
              enabled: true,
              onChanged: (next) => setState(() => write(next)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens the list of [field] and picks [option] from it.
Future<void> _pick(WidgetTester tester, String field, String option) async {
  await tester.ensureVisible(_field(field));
  await tester.tap(_field(field));
  await pumpFeatureUi(tester);
  await tester.tap(
    find.byWidgetPredicate(
      (widget) => widget is CatchMenuRow && widget.item.label == option,
    ),
  );
  await pumpFeatureUi(tester);
}

Finder _picked(String field, String option) =>
    find.descendant(of: _field(field), matching: find.text(option));

Finder _field(String title) => find.byWidgetPredicate(
  (widget) => widget is CatchChoiceField && widget.label == title,
);
