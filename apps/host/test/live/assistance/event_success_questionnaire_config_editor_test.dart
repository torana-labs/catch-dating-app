import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_host_app/live/assistance/event_success_questionnaire_config_editor.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a picked set shows its questions', (tester) async {
    var value = const EventSuccessQuestionnaireConfig.defaultTemplate();
    await _pumpEditor(tester, value: value, onChanged: (next) => value = next);

    expect(find.text("Tonight I'm most up for"), findsOneWidget);
    expect(
      find.text(
        'Easy conversation · Playful competition · A quieter, deeper chat · Meeting a few new people',
      ),
      findsOneWidget,
    );

    await _choose(tester, 'Playful');
    expect(value.templateId, EventSuccessQuestionnairePackLibrary.flirtyId);
    expect(find.text('The conversations I enjoy most are'), findsOneWidget);
  });

  testWidgets('own questions change as they are typed and never go blank', (
    tester,
  ) async {
    var value = const EventSuccessQuestionnaireConfig.customTemplate();
    final before = value.customQuestions.first.prompt;
    await _pumpEditor(tester, value: value, onChanged: (next) => value = next);

    final prompt = find.descendant(
      of: find.byKey(
        ValueKey(
          'custom-questionnaire-question-${value.customQuestions.first.id}-prompt',
        ),
      ),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(prompt);
    await tester.enterText(prompt, 'What made you laugh this week?');
    await tester.pump();
    expect(
      value.customQuestions.first.prompt,
      'What made you laugh this week?',
    );

    await tester.enterText(prompt, '');
    await tester.pump();
    expect(value.customQuestions.first.prompt, before);
    expect(
      find.text('Write something here. Until then we keep the last wording.'),
      findsOneWidget,
    );
  });

  testWidgets('own questions survive a look at another set', (tester) async {
    var value = const EventSuccessQuestionnaireConfig.customTemplate();
    await _pumpEditor(tester, value: value, onChanged: (next) => value = next);
    final before = value.customQuestions.length;
    final add = find.byKey(const ValueKey('custom-question-add'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump();
    expect(value.customQuestions, hasLength(before + 1));

    await _choose(tester, 'Playful');
    expect(value.usesCustom, isFalse);
    await _choose(tester, 'Custom');
    expect(value.customQuestions, hasLength(before + 1));
  });
}

Future<void> _pumpEditor(
  WidgetTester tester, {
  required EventSuccessQuestionnaireConfig value,
  required ValueChanged<EventSuccessQuestionnaireConfig> onChanged,
}) {
  var current = value;
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) =>
                EventSuccessQuestionnaireConfigEditor(
                  value: current,
                  onChanged: (next) {
                    setState(() => current = next);
                    onChanged(next);
                  },
                ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _choose(WidgetTester tester, String label) async {
  final tile = find.byWidgetPredicate(
    (widget) => widget is CatchChoiceTile && widget.title == label,
  );
  await tester.ensureVisible(tile);
  await tester.tap(tile);
  await tester.pump();
}
