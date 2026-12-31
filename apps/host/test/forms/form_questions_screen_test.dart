import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_section.dart';
import 'package:catch_forms/parts/host_form_question_tile.dart';
import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/form_questions_body.dart';
import 'package:catch_host_app/forms/form_questions_state.dart';
import 'package:catch_host_app/forms/form_section_sheet.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/forms/forms_fixtures.dart';

/// Records every draft command the question sheet sends.
class _Editor extends Fake implements HostFormEditorController {
  final updates = <Map<String, Object?>>[];
  final moves = <(int, int, int)>[];
  final sectionMoves = <(String, int)>[];
  final removed = <(int, int)>[];
  final removedChoices = <(int, int, int)>[];

  @override
  void removeOption(int sectionIndex, int questionIndex, int optionIndex) =>
      removedChoices.add((sectionIndex, questionIndex, optionIndex));

  @override
  void updateQuestion(
    int sectionIndex,
    int questionIndex, {
    String? label,
    String? helpText,
    bool clearHelpText = false,
    HostFormQuestionKind? kind,
    bool? required,
    String? canonicalFieldId,
    bool clearCanonicalField = false,
    HostFormPrivacyClass? privacyClass,
    HostFormPrefillPolicy? prefillPolicy,
    HostFormPresentation? hostPresentation,
    HostFormAnswerDestination? answerDestination,
    bool? eventProfileAudience,
    bool? usedForGrouping,
    bool? allowsOther,
    HostFormQuestionValidation? validation,
  }) => updates.add({
    'at': (sectionIndex, questionIndex),
    'helpText': ?helpText,
    'kind': ?kind,
    'usedForGrouping': ?usedForGrouping,
    'allowsOther': ?allowsOther,
    'validation': ?validation,
  });

  @override
  void moveQuestion(int sectionIndex, int questionIndex, int delta) =>
      moves.add((sectionIndex, questionIndex, delta));

  @override
  void moveQuestionToSection({
    required String questionId,
    required int targetSectionIndex,
  }) => sectionMoves.add((questionId, targetSectionIndex));

  @override
  void removeQuestion(int sectionIndex, int questionIndex) =>
      removed.add((sectionIndex, questionIndex));
}

HostFormDefinition _definition() {
  final base = HostFormDefinition.fromMap(const {
    'schemaVersion': 1,
    'title': 'Quiz night',
    'description': null,
    'purpose': 'general',
    'identityPolicy': 'anonymous',
    'sections': [
      {
        'sectionId': 'placeholder',
        'title': 'Placeholder',
        'description': null,
        'pageBreak': false,
        'questions': <Object?>[],
      },
    ],
    'logicRules': <Object?>[],
    'appearance': {
      'preset': 'minimal',
      'logoAssetId': null,
      'coverAssetId': null,
      'activityKind': null,
    },
    'availability': {
      'opensAt': null,
      'closesAt': null,
      'responseLimit': null,
      'closedMessage': null,
    },
    'consent': {
      'consentCopy': 'I consent.',
      'consentVersion': 'v1',
      'retentionCopy': 'Kept for this form.',
    },
    'completion': {
      'title': 'Thanks',
      'message': null,
      'actionKind': 'none',
      'actionLabel': null,
      'actionUrl': null,
    },
  });
  return base
      .replaceSection(
        0,
        HostFormSection.create(sectionId: 'about', title: 'About you')
            .addQuestion(formQuestion('name', 'Your name'))
            .addQuestion(
              formQuestion(
                'teams',
                'Team size',
                kind: HostFormQuestionKind.number,
              ),
            ),
      )
      .addSection(
        HostFormSection.create(
          sectionId: 'night',
          title: 'On the night',
        ).addQuestion(
          formQuestion('files', 'Your photos', kind: HostFormQuestionKind.file),
        ),
      );
}

Future<_Editor> _pumpSheet(
  WidgetTester tester, {
  required int section,
  required int question,
  TextScaler textScaler = TextScaler.noScaling,
  Size size = const Size(390, 3200),
  HostFormDefinition? definition,
  VoidCallback? onRemoved,
}) async {
  final editor = _Editor();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: CatchRoot(
        child: CatchScreen(
          body: CatchPageBody.screen(
            child: HostFormQuestionSheet(
              definition: definition ?? _definition(),
              sectionIndex: section,
              questionIndex: question,
              editor: editor,
              onRemoved: onRemoved ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return editor;
}

void main() {
  setUpAll(loadCatchTestFonts);
  group('Question settings', () {
    testWidgets('a text question offers its answer type, help text, profile '
        'use, place, length and format rules and the advanced choices', (
      tester,
    ) async {
      await _pumpSheet(tester, section: 0, question: 0);

      for (final label in [
        'Answer type',
        'Help text',
        'Profile use',
        'Move to section',
        'Move up',
        'Move down',
        'Minimum characters',
        'Maximum characters',
        'Text format',
        'Custom validation message',
        'Data classification',
        'Prefill behavior',
        'Where you see this answer',
        'Remove question',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(find.text('Minimum value'), findsNothing);
    });

    testWidgets('help text and rules save when they lose focus', (
      tester,
    ) async {
      final editor = await _pumpSheet(tester, section: 0, question: 1);

      expect(find.text('Minimum value'), findsOneWidget);
      expect(find.text('Maximum value'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('host-form-rule-min-number-teams-null')),
        '2.5',
      );
      await tester.enterText(
        find.byKey(const ValueKey('host-form-question-help-teams-null')),
        'Count yourself in',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.tap(find.text('Answer rules'));
      await pumpFeatureUi(tester);

      final validation = editor.updates
          .map((update) => update['validation'])
          .whereType<HostFormQuestionValidation>()
          .last;
      expect(validation.minNumber, 2.5);
      expect(
        editor.updates.map((update) => update['helpText']).whereType<String>(),
        contains('Count yourself in'),
      );
    });

    testWidgets('a question that can shape groups has a switch for it', (
      tester,
    ) async {
      final editor = await _pumpSheet(tester, section: 0, question: 1);
      final groups = find.byKey(
        const ValueKey('host-form-question-groups-teams'),
      );
      await ensureCentered(tester, groups);
      await tester.tap(groups);
      await pumpFeatureUi(tester);
      expect(editor.updates.map((update) => update['usedForGrouping']), [true]);

      // A file can't put anyone in a group, so it isn't offered.
      await _pumpSheet(tester, section: 1, question: 0);
      expect(find.text('Use to form groups'), findsNothing);
    });

    testWidgets('a question with one answer to pick can offer Other', (
      tester,
    ) async {
      final editor = await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        definition: _definition().replaceSection(
          0,
          HostFormSection.create(
            sectionId: 'about',
            title: 'About you',
          ).addQuestion(
            formQuestion(
              'college',
              'Your college',
              kind: HostFormQuestionKind.singleChoice,
            ),
          ),
        ),
      );
      final other = find.byKey(
        const ValueKey('host-form-question-other-college'),
      );
      await ensureCentered(tester, other);
      await tester.tap(other);
      await pumpFeatureUi(tester);
      expect(editor.updates.map((update) => update['allowsOther']), [true]);

      await _pumpSheet(tester, section: 0, question: 1);
      expect(find.text('Offer “Other”'), findsNothing);
    });

    testWidgets('a file question limits files, size and types', (tester) async {
      await _pumpSheet(tester, section: 1, question: 0);

      expect(find.text('Maximum files'), findsOneWidget);
      expect(find.text('Maximum size per file (MB)'), findsOneWidget);
      expect(find.text('Allowed types (comma separated)'), findsOneWidget);
      expect(find.text('Move up'), findsOneWidget);
    });

    testWidgets('moves the question and removes it', (tester) async {
      var closed = 0;
      final editor = await _pumpSheet(
        tester,
        section: 0,
        question: 1,
        onRemoved: () => closed++,
      );

      await tester.tap(
        find.byKey(const ValueKey('host-form-question-up-teams')),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-form-question-down-teams')),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-form-question-remove-teams')),
      );
      await pumpFeatureUi(tester);

      expect(editor.moves, [(0, 1, -1)]);
      expect(editor.removed, [(0, 1)]);
      expect(closed, 1);
    });

    testWidgets('fits at twice the text size', (tester) async {
      await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        textScaler: const TextScaler.linear(2),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Profile use'), findsOneWidget);
    });
  });

  group('Removing a choice', () {
    HostFormDefinition withChoices(List<String> choices) =>
        _definition().replaceSection(
          0,
          HostFormSection.create(
            sectionId: 'about',
            title: 'About you',
          ).addQuestion(
            formQuestion(
              'pace',
              'Your pace',
              kind: HostFormQuestionKind.singleChoice,
              choices: choices,
            ),
          ),
        );
    // The button's own label comes first; its visible word may follow it.
    Finder remove(String choice) =>
        find.bySemanticsLabel(RegExp('^Remove ${RegExp.escape(choice)}'));

    testWidgets('each choice has a Remove that names it', (tester) async {
      final editor = await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        definition: withChoices(['Easy', 'Steady', 'Fast']),
      );

      expect(find.text('Choices'), findsOneWidget);
      expect(remove('Fast'), findsOneWidget);
      await tester.tap(remove('Steady'));
      expect(editor.removedChoices, [(0, 0, 1)]);
    });

    testWidgets('two choices are the fewest, so neither can go', (
      tester,
    ) async {
      await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        definition: withChoices(['Easy', 'Steady']),
      );

      expect(remove('Easy'), findsNothing);
      expect(remove('Steady'), findsNothing);
    });

    testWidgets('fits 320 wide at twice the text size', (tester) async {
      final editor = await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        size: const Size(320, 6400),
        textScaler: const TextScaler.linear(2),
        definition: withChoices([
          'Easy',
          'Steady for the whole route, with one stop',
          'Fast',
        ]),
      );

      expect(tester.takeException(), isNull);
      await tester.tap(remove('Steady for the whole route, with one stop'));
      expect(editor.removedChoices, [(0, 0, 1)]);
    });
  });

  group('Question builder sections', () {
    final definition = _definition();
    HostFormQuestionsState state({
      HostFormQuestionsSave save = HostFormQuestionsSave.saved,
      List<String> issues = const [],
    }) => HostFormQuestionsState(
      status: HostFormQuestionsStatus.content,
      questions: HostFormQuestionsState.slots(definition),
      sections: HostFormQuestionsState.sectionsOf(definition),
      save: save,
      issues: issues,
    );

    testWidgets('groups questions under their sections, with Edit, Add a '
        'section and every answer type', (tester) async {
      final edited = <String>[];
      final settings = <String>[];
      var addSection = 0;
      var moreKinds = 0;
      await pumpFormsBody(
        tester,
        HostFormQuestionsBody(
          state: HostFormQuestionsState(
            status: HostFormQuestionsStatus.content,
            questions: HostFormQuestionsState.slots(definition),
            sections: HostFormQuestionsState.sectionsOf(definition),
            openQuestionId: 'name',
          ),
          onOpen: (_) {},
          onRequiredChanged: (_, _) {},
          onLabelChanged: (_, _) {},
          onOptionChanged: (_, _, _) {},
          onAddOption: (_) {},
          onRemove: (_) {},
          onAdd: (_) {},
          onRetrySave: () {},
          onSettings: (slot) => settings.add(slot.question.questionId),
          onEditSection: edited.add,
          onAddSection: () => addSection++,
          onMoreKinds: () => moreKinds++,
        ),
      );

      expect(find.text('About you'), findsOneWidget);
      expect(find.text('On the night'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('host-forms-section-night')),
          matching: find.text('Your photos'),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('host-forms-section-night')),
          matching: find.text('Edit'),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-forms-question-settings-name')),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('host-forms-add-section')),
      );
      await tester.tap(find.byKey(const ValueKey('host-forms-add-section')));
      await tester.ensureVisible(
        find.byKey(const ValueKey('host-forms-add-more')),
      );
      await tester.tap(find.byKey(const ValueKey('host-forms-add-more')));

      expect(edited, ['night']);
      expect(settings, ['name']);
      expect([addSection, moreKinds], [1, 1]);
    });

    testWidgets('clearing a question or a choice to retype it keeps the '
        'builder open', (tester) async {
      var draft = _definition().replaceSection(
        0,
        HostFormSection.create(
          sectionId: 'about',
          title: 'About you',
        ).addQuestion(
          formQuestion(
            'pace',
            'Untitled question',
            kind: HostFormQuestionKind.singleChoice,
            choices: ['Easy', 'Steady'],
          ),
        ),
      );
      String? openQuestionId = 'pace';
      void replace(HostFormQuestion question) {
        final section = draft.sections.first.replaceQuestion(0, question);
        draft = draft.replaceSection(0, section);
      }

      HostFormQuestion pace() => draft.sections.first.questions.first;
      await pumpFormsBody(
        tester,
        StatefulBuilder(
          builder: (context, setState) => HostFormQuestionsBody(
            state: HostFormQuestionsState(
              status: HostFormQuestionsStatus.content,
              questions: HostFormQuestionsState.slots(draft),
              sections: HostFormQuestionsState.sectionsOf(draft),
              openQuestionId: openQuestionId,
            ),
            onOpen: (_) => setState(() => openQuestionId = null),
            onRequiredChanged: (_, _) {},
            onLabelChanged: (_, label) =>
                setState(() => replace(pace().copyWith(label: label))),
            onOptionChanged: (_, index, label) => setState(
              () => replace(
                pace().replaceOption(
                  index,
                  pace().options[index].copyWith(label: label),
                ),
              ),
            ),
            onAddOption: (_) {},
            onRemove: (_) {},
            onAdd: (_) {},
            onRetrySave: () {},
          ),
        ),
      );
      final wording = find.byKey(
        const ValueKey('host-forms-question-label-pace'),
      );
      final choice = find.byKey(const ValueKey('host-forms-option-pace-1'));

      await tester.enterText(wording, '');
      await tester.enterText(choice, '');
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('A new question'), findsOneWidget);
      expect(pace().label, isEmpty);
      expect(pace().options.last.label, isEmpty);

      await tester.enterText(wording, 'Your pace');
      await tester.pump();
      expect(pace().label, 'Your pace');

      // Closed, a choice with no wording still has a name.
      await tester.tap(
        find.descendant(
          of: find.byType(CatchIndexRow),
          matching: find.text('Your pace'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Choice 2'), findsOneWidget);
    });

    testWidgets('a conflict offers Reload and issues show their count', (
      tester,
    ) async {
      var reloaded = 0;
      await pumpFormsBody(
        tester,
        HostFormQuestionsBody(
          state: state(
            save: HostFormQuestionsSave.conflict,
            issues: const ['Add a label to every question.'],
          ),
          onOpen: (_) {},
          onRequiredChanged: (_, _) {},
          onLabelChanged: (_, _) {},
          onOptionChanged: (_, _, _) {},
          onAddOption: (_) {},
          onRemove: (_) {},
          onAdd: (_) {},
          onRetrySave: () {},
          onReload: () => reloaded++,
        ),
      );

      expect(find.text('This form changed elsewhere'), findsOneWidget);
      expect(find.text('Fix 1 form issue'), findsOneWidget);
      expect(find.text('Add a label to every question.'), findsOneWidget);
      await tester.tap(find.text('Reload form'));
      expect(reloaded, 1);
    });
  });

  group('Section sheet and answer types', () {
    testWidgets('renames, adds to, moves and removes a section', (
      tester,
    ) async {
      final titles = <String>[];
      final moves = <int>[];
      var added = 0;
      var removed = 0;
      await pumpFormsBody(
        tester,
        CatchPageBody.screen(
          child: HostFormSectionSheet(
            title: 'About you',
            index: 0,
            count: 2,
            questionCount: 2,
            sectionId: 'about',
            onTitleChanged: titles.add,
            onAddQuestion: () => added++,
            onMove: moves.add,
            onRemove: () => removed++,
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('host-form-section-title-about-About you')),
        'Who you are ',
      );
      await tester.tap(
        find.byKey(const ValueKey('host-form-section-add-about')),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-form-section-up-about')),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-form-section-down-about')),
      );
      await tester.tap(
        find.byKey(const ValueKey('host-form-section-remove-about')),
      );
      await pumpFeatureUi(tester);

      expect(titles, ['Who you are']);
      expect(moves, [1]);
      expect([added, removed], [1, 1]);
    });

    testWidgets('the picker lists all thirteen answer types', (tester) async {
      await pumpFormsBody(
        tester,
        const CatchPageBody.screen(child: HostFormKindPicker()),
      );

      for (final kind in HostFormQuestionKind.values) {
        expect(
          find.byKey(ValueKey('host-form-kind-${kind.name}')),
          findsOneWidget,
          reason: kind.name,
        );
      }
    });
  });

  group('Question tile', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the whole question reads at 375 wide, text x$scale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(375, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: CatchRoot(
              child: CatchScreen(
                body: CatchPageBody.screen(
                  child: HostFormQuestionTile(
                    question: formQuestion(
                      'name',
                      'What should we call you on the night?',
                      required: true,
                    ),
                    open: false,
                    onOpen: () {},
                    onRequiredChanged: (_) {},
                    onLabelChanged: (_) {},
                    onOptionChanged: (_, _) {},
                    onAddOption: () {},
                    onRemove: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);

        expect(tester.takeException(), isNull);
        final title = find.text('What should we call you on the night?');
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: title, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        final chip = find.byKey(
          const ValueKey('host-forms-question-required-name'),
        );
        if (scale >= 2) {
          expect(
            tester.getTopLeft(chip).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
          );
        } else {
          expect(
            tester.getTopLeft(chip).dy,
            lessThan(tester.getBottomLeft(title).dy),
          );
        }
      });
    }
  });
}
