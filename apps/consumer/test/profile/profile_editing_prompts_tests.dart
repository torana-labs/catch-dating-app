// Riverpod reports the shared test-root ProviderScope overrides from the
// library entrypoint against a part file chosen by offset, so the adjacent
// entrypoint ignores cannot attach to the remapped diagnostics. Every part of
// this library carries the ignore so moving imports cannot strand it.

part of 'profile_widgets_test.dart';

void _registerProfileEditingPromptsTests() {
  testWidgets('ProfileTab starts with handoff profile edit sections', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = buildUser(name: 'Suvrat Garg');

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: CatchPane(
              key: const ValueKey('profile-tab-scroll-view'),
              child: ProfileEditor(
                data: CatchData.ready(user),
                uploadState: const PhotoUploadState(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(PhotoGrid), findsOneWidget);
    expect(find.text('Profile strength'), findsNothing);
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('Prompts'), findsOneWidget);
    expect(find.text('About you'), findsOneWidget);
    // Running preferences are not part of the profile.
    expect(find.text('Activity preferences'), findsNothing);
    expect(find.text('Lifestyle'), findsOneWidget);
    expect(find.text(_perfectRunPromptTitle), findsOneWidget);

    final photosSection = find.ancestor(
      of: find.byType(PhotoGrid),
      matching: find.byType(CatchSection),
    );
    _expectPhotosUnderPlainTitle(tester, photosSection);
  });

  testWidgets('ProfileTab omits private discovery filters', (tester) async {
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpProfileTab(tester, user);

    expect(find.text('Discovery'), findsNothing);
    expect(find.text('Interested in'), findsNothing);
    expect(find.text('Age range'), findsNothing);
    expect(find.textContaining('18 – 60+'), findsNothing);
  });

  testWidgets('a picked prompt question saves at once and keeps the answer', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg');
    final alternatePrompt = profilePromptDefinition('favoriteRoute');
    await _pumpEditableProfileTab(tester, user, repository);

    final question = _promptQuestionField(0);
    expect(
      find.descendant(of: question, matching: find.text('Prompt 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: question,
        matching: find.text(_perfectRunPromptTitle),
      ),
      findsOneWidget,
    );

    await tester.tap(question);
    await _pumpProfileSheet(tester);
    expect(_inList(_perfectRunPromptTitle), findsOneWidget);
    await tester.tap(_inList(alternatePrompt.title));
    await _pumpProfileSheet(tester);

    expect(_promptQuestion(tester, 0), alternatePrompt.id);
    final saved = repository.updatedFields?['profilePrompts'] as List<Object?>;
    expect((saved.single as Map)['promptId'], alternatePrompt.id);
    expect((saved.single as Map)['answer'], user.profilePrompts.first.answer);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a prompt question that fails to save goes back and says why', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = Completer<void>();
    final user = buildUser(name: 'Suvrat Garg');
    final alternatePrompt = profilePromptDefinition('favoriteRoute');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.tap(_promptQuestionField(0));
    await _pumpProfileSheet(tester);
    await tester.tap(_inList(alternatePrompt.title));
    await _pumpProfileSheet(tester);
    expect(_promptQuestion(tester, 0), alternatePrompt.id);

    repository.updateCompleter!.completeError(StateError('offline'));
    await _pumpProfileSheet(tester);

    expect(_promptQuestion(tester, 0), user.profilePrompts.first.promptId);
    expect(find.text('Your answer wasn’t saved'), findsOneWidget);
  });

  testWidgets('an answer that failed still says so after another question', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateError = StateError('offline');
    final alternatePrompt = profilePromptDefinition('favoriteRoute');
    await _pumpEditableProfileTab(tester, buildUser(name: 'Asha'), repository);

    await tester.enterText(_inlinePromptEditableText(), 'Updated bio');
    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);
    final notSaved = find.byType(CatchNotice);
    expect(notSaved, findsOneWidget);

    repository.updateError = null;
    await tester.tap(_promptQuestionField(0));
    await _pumpProfileSheet(tester);
    await tester.tap(_inList(alternatePrompt.title));
    await _pumpProfileSheet(tester);
    expect(_promptQuestion(tester, 0), alternatePrompt.id);
    expect(notSaved, findsOneWidget);

    await tester.tap(
      find.descendant(of: notSaved, matching: find.text('Try again')),
    );
    await _pumpProfileSheet(tester);
    expect(notSaved, findsNothing);
    final saved = repository.updatedFields?['profilePrompts'] as List<Object?>;
    expect((saved.single as Map)['promptId'], alternatePrompt.id);
    expect((saved.single as Map)['answer'], 'Updated bio');
  });

  testWidgets('prompt answer trims and saves implicitly when focus leaves', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.enterText(_inlinePromptEditableText(), ' Updated bio ');
    expect(find.byKey(const ValueKey('catch-field-done')), findsNothing);

    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields?['profilePrompts'], [
      containsPair('answer', 'Updated bio'),
    ]);
    expect(
      tester
          .widget<EditableText>(_inlinePromptEditableText())
          .focusNode
          .hasFocus,
      isFalse,
    );
    expect(find.byKey(const ValueKey('catch-field-saved')), findsOneWidget);
  });

  testWidgets('a question and an answer that save together both land', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = Completer<void>();
    final user = buildUser(name: 'Suvrat Garg');
    final originalAnswer = user.profilePrompts.first.answer;
    final alternatePrompt = profilePromptDefinition('favoriteRoute');
    const updatedAnswer =
        'The answer that blurred while the question was saving.';
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.tap(_promptQuestionField(0));
    await _pumpProfileSheet(tester);
    await tester.tap(_inList(alternatePrompt.title));
    await _pumpProfileSheet(tester);
    await tester.enterText(_promptAnswerEditableText(0), updatedAnswer);
    tester
        .widget<EditableText>(_promptAnswerEditableText(0))
        .focusNode
        .unfocus();
    await tester.pump();

    expect(repository.updateHistory, hasLength(1));
    final questionSave =
        repository.updateHistory.single['profilePrompts'] as List<Object?>;
    expect((questionSave.single as Map)['promptId'], alternatePrompt.id);
    expect((questionSave.single as Map)['answer'], originalAnswer);

    repository.updateCompleter!.complete();
    await _pumpProfileSheet(tester);

    expect(repository.updateHistory, hasLength(2));
    final answerSave =
        repository.updateHistory.last['profilePrompts'] as List<Object?>;
    expect((answerSave.single as Map)['promptId'], alternatePrompt.id);
    expect((answerSave.single as Map)['answer'], updatedAnswer);
    expect(repository.updatedFields, repository.updateHistory.last);
  });

  testWidgets('a prompt cleared and answered again is saved under the question '
      'it shows', (tester) async {
    final repository = FakeProfileEditUserProfileRepository();
    final picked = profilePromptDefinition('favoriteRoute');
    final answered = buildUser(name: 'Asha');
    await _pumpEditableProfileTab(tester, answered, repository);
    await tester.tap(_promptQuestionField(0));
    await _pumpProfileSheet(tester);
    await tester.tap(_inList(picked.title));
    await _pumpProfileSheet(tester);

    Future<void> arrives(List<ProfilePromptAnswer> prompts) async {
      final user = answered.copyWith(profilePrompts: prompts);
      repository.latestProfile = user;
      await tester.pumpWidget(_editableProfileTab(user, repository));
      await _pumpProfileSheet(tester);
    }

    await arrives([
      profilePromptAnswerFor(definition: picked, answer: 'The sea wall.'),
    ]);
    await tester.enterText(_promptAnswerEditableText(0), '');
    await _blurPromptAnswer(tester);
    await arrives([]);
    final shown = _promptQuestion(tester, 0);
    await tester.enterText(_promptAnswerEditableText(0), 'A long lunch.');
    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);

    final saved = repository.updatedFields?['profilePrompts'] as List<Object?>;
    expect((saved.single as Map)['promptId'], shown);
    expect((saved.single as Map)['answer'], 'A long lunch.');
  });

  testWidgets('a question picked before its answer sends nothing yet', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final picked = profilePromptDefinition('favoriteRoute');
    await _pumpEditableProfileTab(
      tester,
      buildUser(name: 'Asha', profilePrompts: const []),
      repository,
    );
    await tester.tap(_promptQuestionField(0));
    await _pumpProfileSheet(tester);
    await tester.tap(_inList(picked.title));
    await _pumpProfileSheet(tester);
    expect(_promptQuestion(tester, 0), picked.id);
    expect(repository.updateHistory, isEmpty);

    await tester.enterText(_promptAnswerEditableText(0), 'The sea wall.');
    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);
    final saved = repository.updatedFields?['profilePrompts'] as List<Object?>;
    expect((saved.single as Map)['promptId'], picked.id);
  });

  testWidgets(
    'profile prompt cards remain capped at the three-prompt contract',
    (tester) async {
      final prompts = [
        for (final promptId in defaultProfilePromptIds.take(
          maxProfilePromptAnswers,
        ))
          profilePromptAnswerFor(
            definition: profilePromptDefinition(promptId),
            answer: 'Answer for $promptId',
          ),
      ];
      await _pumpProfileTab(
        tester,
        buildUser(name: 'Suvrat Garg', profilePrompts: prompts),
      );

      expect(
        find.byType(ProfilePromptSection),
        findsNWidgets(maxProfilePromptAnswers),
      );
      for (var index = 0; index < maxProfilePromptAnswers; index++) {
        expect(
          find.byKey(ValueKey('profile-prompt-card-$index')),
          findsOneWidget,
        );
      }
      expect(find.byKey(const ValueKey('profile-prompt-3')), findsNothing);
    },
  );
}
