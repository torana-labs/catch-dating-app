import 'package:catch_formats/domain/event_success_feature_state.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_host_app/live/assistance/event_success_setup_body.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('setup body uses explanatory cards for live guide choices', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    var attendeePrompt = '';
    var draftChanges = 0;
    var draft =
        EventSuccessHostDraft.fromFormat(
              EventFormatSnapshot.fromActivityKind(ActivityKind.pickleball),
              targetAttendeeCount: 16,
            )
            .withModuleSelection(
              EventSuccessModuleCatalog.guidedRotations.id,
              true,
            )
            .withModuleSelection(EventSuccessModuleCatalog.liveReveal.id, true)
            .withModuleSelection(
              EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
              true,
            )
            .copyWith(
              structureConfig: const EventSuccessStructureConfig(
                unitKind: EventSuccessUnitKind.pairs,
                unitSize: 2,
                rotationIntervalMinutes: 15,
              ),
            );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) {
                return EventSuccessSetupBody(
                  draft: draft,
                  eventFormat: EventFormatSnapshot.fromActivityKind(
                    ActivityKind.pickleball,
                  ),
                  targetAttendeeCount: 16,
                  attendeePrompt: attendeePrompt,
                  onChanged: (update) {
                    draftChanges += 1;
                    setState(() => draft = update(draft));
                  },
                  onAttendeePromptChanged: (next) =>
                      setState(() => attendeePrompt = next),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Format'), findsOneWidget);
    expect(find.text('Pickleball'), findsOneWidget);
    expect(find.text('Customize'), findsOneWidget);
    expect(_section('Before the event'), findsNothing);
    expect(_section('When people arrive'), findsNothing);
    expect(_section('During the event'), findsNothing);

    await tester.tap(find.text('Customize'));
    await tester.pump();

    expect(_section('Before the event'), findsOneWidget);
    expect(_section('When people arrive'), findsOneWidget);
    expect(_section('During the event'), findsOneWidget);
    expect(_section('After the event'), findsNothing);
    expect(
      tester.getTopLeft(_section('Before the event')).dy,
      lessThan(tester.getTopLeft(_section('When people arrive')).dy),
    );
    expect(
      tester.getTopLeft(_section('When people arrive')).dy,
      lessThan(tester.getTopLeft(_section('During the event')).dy),
    );
    for (final title in [
      EventSuccessModuleCatalog.crowdBalance.title,
      EventSuccessModuleCatalog.checkIn.title,
      EventSuccessModuleCatalog.wingmanRequests.title,
      EventSuccessModuleCatalog.contextualOpeners.title,
      EventSuccessModuleCatalog.decomposedFeedback.title,
      EventSuccessModuleCatalog.hostAnalytics.title,
      EventSuccessModuleCatalog.safetyControls.title,
    ]) {
      expect(_field(title), findsNothing);
    }

    expect(_picked('Switch partners every', '15 min'), findsOneWidget);
    expect(_picked('Reveal countdown', '10s'), findsOneWidget);
    expect(
      _fieldToggle(EventSuccessModuleCatalog.liveReveal.title),
      findsOneWidget,
    );

    await _tapToggle(tester, EventSuccessModuleCatalog.liveReveal.title);
    await tester.pump();
    expect(
      draft.isModuleSelected(EventSuccessModuleCatalog.liveReveal.id),
      isFalse,
    );

    await tester.ensureVisible(find.text('Done'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(
      _fieldToggle(EventSuccessModuleCatalog.liveReveal.title),
      findsNothing,
    );
    expect(
      draft.isModuleSelected(EventSuccessModuleCatalog.liveReveal.id),
      isFalse,
    );

    await tester.ensureVisible(find.text('Customize'));
    await tester.pump();
    await tester.tap(find.text('Customize'));
    await tester.pump();
    expect(
      _fieldToggle(EventSuccessModuleCatalog.liveReveal.title),
      findsOneWidget,
    );
    expect(
      draft.isModuleSelected(EventSuccessModuleCatalog.liveReveal.id),
      isFalse,
    );

    await _tapToggle(tester, EventSuccessModuleCatalog.liveReveal.title);
    await tester.pump();
    expect(
      draft.isModuleSelected(EventSuccessModuleCatalog.liveReveal.id),
      isTrue,
    );
    expect(draftChanges, 2);

    expect(_choice('Ask everyone to choose', selected: true), findsOneWidget);
    await _tapChoice(tester, 'Pick people from their group');
    await tester.pump();
    expect(
      draft.conversationGraphConsentMode,
      EventSuccessConversationGraphConsentMode.optOut,
    );
    expect(
      _choice('Pick people from their group', selected: true),
      findsOneWidget,
    );

    await _pick(tester, 'Switch partners every', '20 min');
    expect(draft.structureConfig.rotationIntervalMinutes, 20);
    expect(_picked('Switch partners every', '20 min'), findsOneWidget);
    await _pick(tester, 'Switch partners every', 'No timer');
    expect(draft.structureConfig.rotationIntervalMinutes, isNull);

    await _pick(tester, 'Reveal countdown', '15s');
    expect(draft.structureConfig.revealCountdownSeconds, 15);
    expect(_picked('Reveal countdown', '15s'), findsOneWidget);

    expect(_section('How the room is grouped'), findsOneWidget);
    expect(_section('Conversation questions'), findsOneWidget);
    expect(_choice('Hints only', selected: true), findsOneWidget);

    await _tapChoice(tester, 'Hints and pairing');
    await tester.pump();
    expect(
      draft.isModuleSelected(
        EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
      ),
      isTrue,
    );
    expect(draft.compatibilityAffectsRanking, isTrue);
    expect(_choice('Hints and pairing', selected: true), findsOneWidget);

    await _tapChoice(tester, 'Off');
    await tester.pump();
    expect(
      draft.isModuleSelected(
        EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
      ),
      isFalse,
    );
    expect(draft.compatibilityAffectsRanking, isFalse);
    expect(_choice('Off', selected: true), findsOneWidget);
  });

  testWidgets('an emptied goal is asked for and the last one stays', (
    tester,
  ) async {
    var draft = EventSuccessHostDraft.fromFormat(
      EventFormatSnapshot.fromActivityKind(ActivityKind.pickleball),
      targetAttendeeCount: 16,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => EventSuccessSetupBody(
                draft: draft,
                eventFormat: EventFormatSnapshot.fromActivityKind(
                  ActivityKind.pickleball,
                ),
                targetAttendeeCount: 16,
                attendeePrompt: null,
                onChanged: (update) => setState(() => draft = update(draft)),
                onAttendeePromptChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    final goal = find.descendant(
      of: find.byKey(const ValueKey('eventSuccessGoal')),
      matching: find.byType(TextField),
    );
    final before = draft.hostGoal;
    await tester.enterText(goal, 'Everyone plays twice');
    await tester.pump();
    expect(draft.hostGoal, 'Everyone plays twice');
    await tester.enterText(goal, '');
    await tester.pump();
    expect(draft.hostGoal, before);
    expect(find.textContaining('Add a goal'), findsOneWidget);
  });

  testWidgets(
    'grouping stays hidden for a whole-group guide without grouping tools',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      var draft = EventSuccessHostDraft.fromFormat(
        EventFormatSnapshot.fromActivityKind(ActivityKind.socialRun),
        targetAttendeeCount: 20,
      );
      for (final module in [
        EventSuccessModuleCatalog.microPods,
        EventSuccessModuleCatalog.guidedRotations,
        EventSuccessModuleCatalog.liveReveal,
      ]) {
        draft = draft.withModuleSelection(module.id, false);
      }
      draft = draft.copyWith(
        structureConfig: const EventSuccessStructureConfig(
          unitKind: EventSuccessUnitKind.wholeGroup,
          unitSize: 20,
          unitCount: 1,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: EventSuccessSetupBody(
                draft: draft,
                eventFormat: EventFormatSnapshot.fromActivityKind(
                  ActivityKind.socialRun,
                ),
                targetAttendeeCount: 20,
                attendeePrompt: null,
                onChanged: (_) {},
                onAttendeePromptChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Format'), findsOneWidget);
      expect(_section('During the event'), findsNothing);
      await tester.tap(find.text('Customize'));
      await tester.pump();

      expect(find.text('How the room is grouped'), findsNothing);
      expect(_list('Switch partners every'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Finder _list(String label) => find.byWidgetPredicate(
  (widget) => widget is CatchChoiceField<int> && widget.label == label,
);

Finder _picked(String label, String value) =>
    find.descendant(of: _list(label), matching: find.text(value));

Future<void> _pick(WidgetTester tester, String label, String value) async {
  await tester.ensureVisible(_list(label));
  await tester.tap(_list(label));
  await pumpFeatureUi(tester);
  await tester.tap(find.text(value));
  await pumpFeatureUi(tester);
}

Future<void> _tapChoice(WidgetTester tester, String label) async {
  final finder = _choice(label);
  await tester.ensureVisible(finder);
  await tester.pump();
  _invokeChoiceWidget(tester, finder);
}

void _invokeChoiceWidget(WidgetTester tester, Finder finder) {
  final widget = tester.widgetList<Widget>(finder).last;
  if (widget case final CatchChip chip) {
    chip.onTap!();
  } else if (widget case final CatchChoiceTile card) {
    card.onTap!();
  }
}

Future<void> _tapToggle(WidgetTester tester, String label) async {
  final finder = _fieldToggle(label);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

Finder _fieldToggle(String label) {
  return _field(label);
}

Finder _field(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is CatchSettingRow && widget.title == label,
  );
}

Finder _section(String title) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is CatchSection &&
        (widget.title == title || widget.kicker == title),
  );
}

Finder _choice(String label, {bool? selected}) {
  return find.byWidgetPredicate(
    (widget) =>
        (widget is CatchChip &&
            widget.mode != null &&
            widget.label == label &&
            (selected == null || widget.selected == selected)) ||
        (widget is CatchChoiceTile &&
            widget.title == label &&
            (selected == null || widget.selected == selected)),
    skipOffstage: false,
  );
}
