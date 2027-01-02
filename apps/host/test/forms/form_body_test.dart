import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/form_detail_body.dart';
import 'package:catch_host_app/forms/form_questions_body.dart';
import 'package:catch_host_app/forms/form_questions_state.dart';
import 'package:catch_host_app/forms/form_state.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

class _FormCalls {
  final opened = <HostFormInboxEntry>[];
  final letIn = <HostFormInboxEntry>[];
  int seeAll = 0;
  int change = 0;
  int share = 0;
  int edit = 0;
  int publish = 0;
  int results = 0;
  int payments = 0;
}

Future<_FormCalls> _pumpForm(WidgetTester tester, HostFormState? state) async {
  final calls = _FormCalls();
  await pumpFormsBody(
    tester,
    HostFormDetailBody(
      data: state == null ? const CatchData.loading() : CatchData.ready(state),
      now: formsNow,
      onOpenResponse: calls.opened.add,
      onLetIn: calls.letIn.add,
      onSeeAll: () => calls.seeAll++,
      onChangeConsequences: () => calls.change++,
      onResults: () => calls.results++,
      onPayments: () => calls.payments++,
    ),
    title: state?.form.title ?? 'Form',
    titleCard: HostFormTitleCard(
      state: state,
      onShare: () => calls.share++,
      onEditQuestions: () => calls.edit++,
      onPublish: () => calls.publish++,
    ),
  );
  return calls;
}

void main() {
  group('A form', () {
    testWidgets('shows its version, the latest answer on a form nobody '
        'reviews, and opens Results and Payments', (tester) async {
      final latest = formEntry(id: 'mira', name: 'Mira Das', review: null);
      final calls = await _pumpForm(
        tester,
        HostFormState(
          form: formSummary(),
          versionLine: 'Form · Version 3',
          latest: latest,
        ),
      );

      expect(find.textContaining('Form · Version 3'), findsOneWidget);
      expect(find.text('Latest answer'), findsOneWidget);
      expect(find.text('Mira Das'), findsOneWidget);
      await tester.tap(find.text('Mira Das'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('host-form-results')),
      );
      await tester.tap(find.byKey(const ValueKey('host-form-results')));
      await tester.tap(find.byKey(const ValueKey('host-form-payments')));
      expect(calls.opened.single.entryId, 'entry-mira');
      expect([calls.results, calls.payments], [1, 1]);
    });

    testWidgets('says nothing of who waits until it knows', (tester) async {
      for (final pending in [true, false]) {
        await _pumpForm(
          tester,
          HostFormState(form: formSummary(), waitingPending: pending),
        );
        expect(
          find.text('Waiting for you'),
          pending ? findsNothing : findsOneWidget,
        );
      }
    });

    testWidgets('shows the status, questions, funnel, waiting answers and '
        'what happens next in board order', (tester) async {
      final calls = await _pumpForm(
        tester,
        HostFormState(
          form: formSummary(),
          questionLabels: const ['Your easy pace', 'How far', 'Phone'],
          analytics: formAnalytics,
          waiting: formEntries,
        ),
      );

      expect(find.text('Taking answers'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CatchTitleCard),
          matching: find.text('Join the Sunday run'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('3 questions: Your easy pace, How far, Phone'),
        findsOneWidget,
      );
      expect(find.text('412'), findsOneWidget);
      expect(find.text('23% of opens'), findsOneWidget);
      expect(find.text('64% finished'), findsOneWidget);
      expect(find.text('Waiting for you'), findsOneWidget);
      expect(find.text('3 to review'), findsOneWidget);
      expect(find.text('Tara Menon'), findsOneWidget);
      expect(find.text('Answers'), findsOneWidget);
      expect(find.text('61'), findsNWidgets(2));
      expect(find.text('Add them to People'), findsOneWidget);
      expect(find.text('Send them a message'), findsOneWidget);
      expect(find.text('Share the form'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('host-form-waiting-entry-tara')),
          matching: find.text('Let in'),
        ),
      );
      expect(calls.letIn.single.entryId, 'entry-tara');
      await tester.tap(find.byKey(const ValueKey('host-form-see-all')));
      await tester.tap(find.text('Change'));
      await tester.ensureVisible(find.text('Edit questions'));
      await tester.tap(find.text('Share the form'));
      await tester.tap(find.text('Edit questions'));
      expect(
        [calls.seeAll, calls.change, calls.share, calls.edit],
        [1, 1, 1, 1],
      );
    });

    testWidgets('a draft offers Publish in place of Share', (tester) async {
      final calls = await _pumpForm(
        tester,
        HostFormState(
          form: formSummary(
            status: HostFormLifecycleStatus.draft,
            responses: 0,
            actions: const {},
          ),
        ),
      );

      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('No questions yet'), findsOneWidget);
      expect(find.text('Nobody is waiting.'), findsOneWidget);
      expect(find.text('Nothing else happens yet.'), findsOneWidget);
      expect(find.text('Share the form'), findsNothing);
      await tester.ensureVisible(find.text('Publish'));
      await tester.tap(find.text('Publish'));
      expect(calls.publish, 1);
    });

    testWidgets('a person being let in cannot be let in twice', (tester) async {
      final calls = await _pumpForm(
        tester,
        HostFormState(
          form: formSummary(),
          waiting: formEntries.take(1).toList(),
          lettingIn: const {'application-tara'},
        ),
      );

      await tester.tap(find.text('Let in'));
      expect(calls.letIn, isEmpty);
    });

    testWidgets('a failure to let someone in stands over their row, and a '
        'failed publish over the page', (tester) async {
      await _pumpForm(
        tester,
        HostFormState(
          form: formSummary(),
          waiting: formEntries,
          letInFailures: {'application-ishaan': StateError('full')},
          publishFailure: 'Not published.',
        ),
      );
      final failure = tester.getRect(find.byType(CatchLocalizedErrorBanner));
      expect(
        failure.top,
        greaterThan(tester.getRect(find.text('Tara Menon')).bottom),
      );
      expect(
        failure.bottom,
        lessThan(tester.getRect(find.text('Ishaan Bose')).top),
      );
      expect(find.text('Not published.'), findsOneWidget);
    });

    testWidgets('loading draws a skeleton', (tester) async {
      await _pumpForm(tester, null);
      expect(find.byType(CatchSkeleton), findsWidgets);
    });
  });

  group('Questions', () {
    final questions = HostFormQuestionsState(
      sections: const [
        HostFormQuestionsSection(sectionId: 'about', title: 'About you'),
      ],
      questions: [
        HostFormQuestionSlot(
          sectionIndex: 0,
          questionIndex: 0,
          question: formQuestion(
            'name',
            'What should we call you on the night?',
            required: true,
          ),
        ),
        HostFormQuestionSlot(
          sectionIndex: 0,
          questionIndex: 1,
          question: formQuestion(
            'food',
            'Any food we should know about?',
            kind: HostFormQuestionKind.multiChoice,
            choices: const ['None', 'Vegetarian', 'Jain'],
          ),
        ),
      ],
    );

    testWidgets('one row per question with its kind, whether it must be '
        'answered and its choices, each opening it', (tester) async {
      final opened = <String>[];
      final added = <int>[];
      await pumpFormsBody(
        tester,
        HostFormQuestionsBody(
          data: CatchData.ready(questions),
          onOpen: (slot) => opened.add(slot.question.questionId),
          onAdd: added.add,
          onEditSection: (_) {},
          onAddSection: () {},
          onReload: () {},
        ),
      );

      expect(find.text('Short answer · Required'), findsOneWidget);
      expect(
        find.text('Choices · pick any · Optional\nNone · Vegetarian · Jain'),
        findsOneWidget,
      );
      await tester.tap(find.text('What should we call you on the night?'));
      await tester.tap(find.text('Add question'));
      expect(opened, ['name']);
      expect(added, [0]);
    });
  });
}
