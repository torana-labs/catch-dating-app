import 'package:catch_host_app/events/event_plan_body.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_host_app/events/widgets/event_plan_step_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';

Future<void> _pump(WidgetTester tester, Widget body, {Widget? overlay}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(body: body, overlay: overlay),
      ),
    ),
  );
  await tester.pump();
}

HostEventPlanState _editable({bool counted = true}) {
  final ready = planReady();
  return HostEventPlanState(
    status: ready.status,
    eventTitle: ready.eventTitle,
    plan: ready.plan,
    formatLabel: ready.formatLabel,
    playbookTitle: ready.playbookTitle,
    steps: ready.steps,
    unitKind: ready.unitKind,
    unitSize: ready.unitSize,
    unitCount: counted ? ready.unitCount : null,
    options: ready.options,
    editable: true,
    stepsEditable: true,
    liveControlRevision: 3,
  );
}

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a plan with no set number of teams says it fits the guests', (
    tester,
  ) async {
    final state = _editable(counted: false);
    await _pump(
      tester,
      HostEventPlanBody(
        state: state,
        options: state.options,
        onOption: (_, _) {},
        onRetry: () {},
      ),
    );
    expect(find.text('Teams of ${state.unitSize}'), findsOneWidget);
    expect(find.text('As needed'), findsOneWidget);
  });

  testWidgets('steps open the editor and Add a step adds one', (tester) async {
    final state = _editable();
    final opened = <Object>[];
    await _pump(
      tester,
      HostEventPlanBody(
        state: state,
        options: state.options,
        onOption: (_, _) {},
        onRetry: () {},
        onEditStep: opened.add,
        onAddStep: () => opened.add('add'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-plan-step-1')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-plan-add-step')),
    );
    expect(opened, [1, 'add']);
    // What the line under a step is, is said once for all of them.
    expect(
      find.text('The line under each step is what guests see.'),
      findsOneWidget,
    );
    expect(find.textContaining('Guests see:'), findsNothing);
  });

  testWidgets('a locked plan reads its steps without editing', (tester) async {
    final state = planReady();
    await _pump(
      tester,
      HostEventPlanBody(
        state: state,
        options: state.options,
        onOption: (_, _) {},
        onRetry: () {},
        onEditStep: (_) => fail('locked steps do not open'),
        onAddStep: () => fail('locked steps do not add'),
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('host-event-plan-add-step')),
      findsNothing,
    );
  });

  test('the first edit sends the steps with derived ids', () {
    final state = _editable();
    final steps = state.planSteps;
    expect(steps, hasLength(state.steps.length));
    expect(steps.first.stepId, 'playbook-0');
    expect(steps.first.title, state.steps.first.step.title);
  });

  test('stored overrides replace the playbook run of show', () {
    final plan = eventsPlan().copyWith(
      stepOverrides: const [
        EventSuccessPlanStep(
          stepId: 'host-1',
          title: 'Quiz break',
          durationMinutes: 12,
        ),
      ],
    );
    final steps = EventSuccessRuntime(
      plan: plan,
      event: tonightEvent,
      now: eventsDoors,
    ).runOfShowSteps;
    expect(steps.map((step) => step.title), ['Quiz break']);
    expect(steps.single.id, 'host-1');
    expect(steps.single.durationMinutes, 12);
  });

  testWidgets('a failed step save stays over Save, with what was typed', (
    tester,
  ) async {
    Widget sheet(Object? error) => HostEventPlanStepSheet(
      step: const EventSuccessPlanStep(
        stepId: 'playbook-0',
        title: 'Arrivals',
        durationMinutes: 15,
      ),
      isNew: false,
      onSave: (_) {},
      saveError: error,
    );
    await _pump(tester, const SizedBox.shrink(), overlay: sheet(null));
    expect(find.byType(CatchNotice), findsNothing);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-event-plan-step-title')),
        matching: find.byType(EditableText),
      ),
      'Doors',
    );

    await _pump(
      tester,
      const SizedBox.shrink(),
      overlay: sheet(StateError('not saved')),
    );
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    expect(find.text('Doors'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(CatchNotice)).dy,
      lessThan(
        tester
            .getTopLeft(
              find.byKey(const ValueKey<String>('host-event-plan-step-save')),
            )
            .dy,
      ),
    );
  });

  testWidgets('the step sheet saves the typed step', (tester) async {
    final saved = <EventSuccessPlanStep>[];
    var removed = 0;
    await _pump(
      tester,
      const SizedBox.shrink(),
      overlay: HostEventPlanStepSheet(
        step: const EventSuccessPlanStep(
          stepId: 'playbook-0',
          title: 'Arrivals',
          durationMinutes: 15,
        ),
        isNew: false,
        onSave: saved.add,
        onRemove: () => removed++,
      ),
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-event-plan-step-title')),
        matching: find.byType(EditableText),
      ),
      'Doors',
    );
    await tester.pump();
    await tester.tap(find.text('15 min'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('20 min'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-plan-step-save')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-plan-step-remove')),
    );
    expect(saved.single.title, 'Doors');
    expect(saved.single.stepId, 'playbook-0');
    expect(saved.single.durationMinutes, 20);
    expect(removed, 1);
  });
}
