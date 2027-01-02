import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_section.dart';
import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/form_questions_body.dart';
import 'package:catch_host_app/forms/form_questions_screen.dart';
import 'package:catch_host_app/forms/form_questions_state.dart';
import 'package:catch_host_app/forms/form_section_sheet.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/forms/forms_fixtures.dart';

/// Records every draft command the question sheet sends.
class _Editor extends Fake implements HostFormEditorController {
  final updates = <Map<String, Object?>>[];
  final choices = <(int, String?)>[];
  final addedChoices = <(int, int)>[];

  @override
  void updateOption(
    int sectionIndex,
    int questionIndex,
    int optionIndex, {
    String? label,
  }) => choices.add((optionIndex, label));

  @override
  void addOption(int sectionIndex, int questionIndex) =>
      addedChoices.add((sectionIndex, questionIndex));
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
    'label': ?label,
    'required': ?required,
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

/// An editor whose draft can't be saved.
class _StuckEditor extends HostFormEditorController {
  _StuckEditor(this._stuck);

  final HostFormSaveState _stuck;

  @override
  bool editorBoundTo(String? accountId) => true;

  @override
  Future<HostFormEditorState> build(String organizerId, String formId) async =>
      HostFormEditorState(
        editor: HostFormEditor(
          form: formSummary(),
          definition: _definition(),
          validationIssues: const [],
        ),
        saveState: _stuck,
      );

  @override
  Future<bool> saveNow() async => false;
}

Future<void> _pumpStuck(WidgetTester tester, HostFormSaveState stuck) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host')),
        hostFormEditorControllerProvider(
          'org',
          'form',
        ).overrideWith(() => _StuckEditor(stuck)),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HostFormQuestionsScreen(organizerId: 'org', formId: 'form'),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Finder _inDock(Finder finder) =>
    find.descendant(of: find.byType(CatchDock), matching: finder);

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

  testWidgets('questions that are not saved say so over Save', (tester) async {
    await _pumpStuck(tester, HostFormSaveState.failed);
    expect(
      _inDock(find.textContaining('Your questions weren’t saved')),
      findsOneWidget,
    );
  });

  testWidgets('a form changed elsewhere says so once, over Save after a '
      'press', (tester) async {
    await _pumpStuck(tester, HostFormSaveState.conflict);
    final notice = find.byKey(const ValueKey('host-form-conflict'));
    expect(notice, findsOneWidget);
    expect(_inDock(notice), findsNothing);
    await tester.tap(find.text('Save questions'));
    await pumpFeatureUi(tester);
    expect(notice, findsOneWidget);
    expect(_inDock(notice), findsOneWidget);
  });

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
        'What to say when an answer doesn’t fit',
        'How private the answer is',
        'When we know the answer already',
        'Where you see this answer',
        'Remove question',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(find.text('Minimum value'), findsNothing);
    });

    testWidgets(
      'the wording, whether it is needed, help text and rules save as they '
      'change',
      (tester) async {
        final editor = await _pumpSheet(tester, section: 0, question: 1);

        expect(find.text('Minimum value'), findsOneWidget);
        expect(find.text('Maximum value'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('host-form-rule-min-number')),
          '2.5',
        );
        await tester.enterText(
          find.byKey(const ValueKey('host-form-question-help-teams')),
          'Count yourself in',
        );
        await tester.enterText(
          find.byKey(const ValueKey('host-form-question-label-teams')),
          'How many are you?',
        );
        await tester.tap(
          find.byKey(const ValueKey('host-form-question-required-teams')),
        );
        await pumpFeatureUi(tester);

        expect(
          editor.updates.map((update) => update['label']),
          contains('How many are you?'),
        );
        expect(
          editor.updates.map((update) => update['required']),
          contains(true),
        );
        final validation = editor.updates
            .map((update) => update['validation'])
            .whereType<HostFormQuestionValidation>()
            .last;
        expect(validation.minNumber, 2.5);
        expect(
          editor.updates
              .map((update) => update['helpText'])
              .whereType<String>(),
          contains('Count yourself in'),
        );
      },
    );

    testWidgets('an emptied question stays open and says what it needs', (
      tester,
    ) async {
      final base = _definition();
      await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        definition: base.replaceSection(
          0,
          base.sections.first.replaceQuestion(0, formQuestion('name', '')),
        ),
      );
      expect(find.text('Required'), findsNWidgets(2));
      expect(
        find.byKey(const ValueKey('host-form-question-label-name')),
        findsOneWidget,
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
      final editor = await _pumpSheet(tester, section: 1, question: 0);

      expect(find.text('Maximum files'), findsOneWidget);
      expect(find.text('Largest file'), findsOneWidget);
      final pdf = find.text('PDF');
      await ensureCentered(tester, pdf);
      await tester.tap(pdf);
      await pumpFeatureUi(tester);
      expect(
        (editor.updates.last['validation']! as HostFormQuestionValidation)
            .allowedMimeTypes,
        ['application/pdf'],
      );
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

  group('Choices', () {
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

    testWidgets('each choice is reworded in place, and another added', (
      tester,
    ) async {
      final editor = await _pumpSheet(
        tester,
        section: 0,
        question: 0,
        definition: withChoices(['Easy', 'Steady']),
      );

      await tester.enterText(
        find.byKey(const ValueKey('host-form-option-pace-1')),
        'Fast',
      );
      await tester.tap(find.text('Add a choice'));
      expect(editor.choices, [(1, 'Fast')]);
      expect(editor.addedChoices, [(0, 0)]);
    });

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
      questions: HostFormQuestionsState.slots(definition),
      sections: HostFormQuestionsState.sectionsOf(definition),
      save: save,
      issues: issues,
    );

    testWidgets('groups questions under their sections, each with Edit and '
        'Add question', (tester) async {
      final edited = <String>[];
      final opened = <String>[];
      final added = <int>[];
      var addSection = 0;
      await pumpFormsBody(
        tester,
        HostFormQuestionsBody(
          data: CatchData.ready(state()),
          onOpen: (slot) => opened.add(slot.question.questionId),
          onAdd: added.add,
          onEditSection: edited.add,
          onAddSection: () => addSection++,
          onReload: () {},
        ),
      );

      expect(find.text('About you'), findsOneWidget);
      final night = find.byKey(const ValueKey('host-forms-section-night'));
      for (final label in ['Edit', 'Your photos', 'Add question']) {
        await tester.tap(
          find.descendant(of: night, matching: find.text(label)),
        );
      }
      await tester.tap(find.byKey(const ValueKey('host-forms-add-section')));
      expect(edited, ['night']);
      expect(opened, ['files']);
      expect(added, [1]);
      expect(addSection, 1);
    });

    testWidgets('a question and a choice with no wording still have a name', (
      tester,
    ) async {
      final blank = _definition().replaceSection(
        0,
        HostFormSection.create(sectionId: 'about', title: '').addQuestion(
          formQuestion(
            'pace',
            '',
            kind: HostFormQuestionKind.singleChoice,
            choices: ['Easy', ''],
          ),
        ),
      );
      await pumpFormsBody(
        tester,
        HostFormQuestionsBody(
          data: CatchData.ready(
            HostFormQuestionsState(
              questions: HostFormQuestionsState.slots(blank),
              sections: HostFormQuestionsState.sectionsOf(blank),
            ),
          ),
          onOpen: (_) {},
          onAdd: (_) {},
          onEditSection: (_) {},
          onAddSection: () {},
          onReload: () {},
        ),
      );
      expect(find.text('Section 1'), findsOneWidget);
      expect(find.text('A new question'), findsOneWidget);
      expect(find.textContaining('Easy · Choice 2'), findsOneWidget);
    });

    testWidgets('a conflict offers Reload and issues show their count', (
      tester,
    ) async {
      var reloaded = 0;
      await pumpFormsBody(
        tester,
        HostFormQuestionsBody(
          data: CatchData.ready(
            state(
              save: HostFormQuestionsSave.conflict,
              issues: const ['Add a label to every question.'],
            ),
          ),
          onOpen: (_) {},
          onAdd: (_) {},
          onEditSection: (_) {},
          onAddSection: () {},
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
    testWidgets('renames, moves and removes a section', (tester) async {
      final titles = <String>[];
      final moves = <int>[];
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
            onMove: moves.add,
            onRemove: () => removed++,
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('host-form-section-title-about')),
        'Who you are',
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
      expect(removed, 1);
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
}
