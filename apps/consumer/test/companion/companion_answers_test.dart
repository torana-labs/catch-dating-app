import 'dart:async';

import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const labels = ['Tea', 'Coffee', 'Juice', 'Water', 'Soup'];

  EventSuccessPlan plan(List<int> answers) {
    final event = EventSuccessCompanionFixtures.socialEvent;
    return EventSuccessPlan.defaultForEvent(
      event,
      now: event.startTime,
    ).copyWith(
      questionnaireConfig: EventSuccessQuestionnaireConfig(
        templateId: EventSuccessQuestionnairePackLibrary.customId,
        customQuestions: [
          for (final (index, count) in answers.indexed)
            EventSuccessCompatibilityQuestion(
              id: 'q$index',
              prompt: 'Question number $index',
              options: [
                for (final label in labels.take(count))
                  EventSuccessCompatibilityOption(
                    id: 'q${index}_${label.toLowerCase()}',
                    label: label,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget page(EventSuccessPlan plan, Future<void> Function(List<String>) save) {
    return MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: CompatibilityQuestionnaireSection(
            color: CatchSurfaceColor.games,
            plan: plan,
            response: null,
            actionState: const CompatibilityQuestionnaireActionState(),
            onSaveAnswers: save,
          ),
        ),
      ),
    );
  }

  testWidgets('an answer goes on, and pressing it again goes on too', (
    tester,
  ) async {
    await tester.pumpWidget(page(plan([3, 2]), (_) async {}));
    await tester.tap(find.text('Coffee'));
    await pumpFeatureUi(tester);
    expect(find.text('Question number 1'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Coffee'));
    await pumpFeatureUi(tester);
    expect(find.text('Question number 1'), findsOneWidget);
  });

  testWidgets('a fifth answer makes the question a list', (tester) async {
    List<String>? saved;
    await tester.pumpWidget(
      page(plan([5]), (answers) async => saved = answers),
    );
    expect(find.byType(CatchAnswerInput<String>), findsNothing);
    expect(find.text('Question number 0'), findsOneWidget);
    await tester.tap(find.byType(CatchChoiceField<String>));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Soup'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Save answers'));
    await pumpFeatureUi(tester);
    expect(saved, ['q0_soup']);
  });

  testWidgets('while answers save, they keep their look and stay', (
    tester,
  ) async {
    final saving = Completer<void>();
    await tester.pumpWidget(page(plan([2]), (_) => saving.future));
    await tester.tap(find.text('Tea'));
    await tester.pump();
    await tester.tap(find.text('Save answers'));
    await tester.pump();

    CatchAnswerInput<String> answers() =>
        tester.widget(find.byType(CatchAnswerInput<String>));
    await tester.tap(find.text('Coffee'));
    await tester.pump();
    expect(answers().value, 'q0_tea');
    expect(answers().onChanged, isNotNull);

    saving.complete();
    await pumpFeatureUi(tester);
  });
}
