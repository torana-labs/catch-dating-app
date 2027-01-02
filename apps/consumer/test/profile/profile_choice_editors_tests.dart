// Riverpod reports the shared test-root ProviderScope overrides from the
// library entrypoint against this part file, so the adjacent entrypoint ignores
// cannot attach to the remapped diagnostics.

part of 'profile_widgets_test.dart';

void _registerProfileChoiceEditorsTests() {
  testWidgets('inline prompt choices exclude questions used by other cards', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final favoriteRoute = profilePromptDefinition('favoriteRoute');
    final usedPrompt = profilePromptDefinition('afterEvent');
    final user = buildUser(
      name: 'Suvrat Garg',
      profilePrompts: [
        profilePromptAnswerFor(
          definition: profilePromptDefinition(profilePromptPerfectEventId),
          answer: 'Here for the event.',
        ),
        profilePromptAnswerFor(
          definition: usedPrompt,
          answer: 'Post-run coffee.',
        ),
      ],
    );
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.tap(find.text('Add a prompt'));
    await tester.pump();
    final promptEditor = find.byKey(const ValueKey('profile-prompt-2'));
    await _dragProfileTabUntilVisible(tester, promptEditor);
    await _pumpProfileSheet(tester);
    await tester.ensureVisible(_promptQuestionField(2));
    await tester.tap(_promptQuestionField(2));
    await _pumpProfileSheet(tester);
    expect(_inList(_perfectRunPromptTitle), findsNothing);
    expect(_inList(usedPrompt.title), findsNothing);

    await tester.tap(_inList(favoriteRoute.title));
    await _pumpProfileSheet(tester);

    // A new prompt is saved with its first answer, never before it.
    expect(_promptQuestion(tester, 2), favoriteRoute.id);
    expect(repository.updatedFields, isNull);

    tester
        .widget<EditableText>(_promptAnswerEditableText(2))
        .focusNode
        .requestFocus();
    await tester.pump();
    await tester.enterText(
      _promptAnswerEditableText(2),
      'Sunday loops with a view.',
    );
    await _blurPromptAnswer(tester, index: 2);
    await _pumpProfileSheet(tester);

    expect(promptEditor, findsOneWidget);
    expect(find.byKey(const ValueKey('profile-prompt-card-2')), findsOneWidget);
    expect(_promptAnswerField(2), findsOneWidget);
    expect(repository.updateHistory, hasLength(1));

    final savedPrompts =
        repository.updatedFields?['profilePrompts'] as List<Object?>;
    expect(savedPrompts.map((prompt) => (prompt as Map)['promptId']), [
      profilePromptPerfectEventId,
      'afterEvent',
      'favoriteRoute',
    ]);
    expect((savedPrompts.last as Map)['answer'], 'Sunday loops with a view.');
    expect(find.text('Add a prompt'), findsNothing);
  });

  testWidgets('a height is picked from a list, and the pick saves at once', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg').copyWith(height: null);
    await _pumpEditableProfileTab(tester, user, repository);

    await _openChoice(tester, 'height');

    // Nobody starts at 120 cm: the list opens where most people find theirs.
    expect(find.text('170 cm').hitTestable(), findsOneWidget);
    await tester.tap(find.text('171 cm'));
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields, {'height': 171});
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed prompt answer save stays by its answer', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateError = StateError('Save failed');
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.enterText(_inlinePromptEditableText(), 'Updated bio');
    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields?['profilePrompts'], [
      containsPair('answer', 'Updated bio'),
    ]);
    expect(_inlinePromptEditableText(), findsOneWidget);
    expect(find.text('Your answer wasn’t saved'), findsOneWidget);
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
  });

  testWidgets('prompt edit limits input to the callable length limit', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.enterText(
      _inlinePromptEditableText(),
      'a' * (maximumProfilePromptAnswerLength + 1),
    );
    await tester.pump();
    final editableText = tester.widget<EditableText>(
      _inlinePromptEditableText(),
    );

    expect(
      editableText.controller.text.length,
      maximumProfilePromptAnswerLength,
    );
    final counter = find.text(
      '$maximumProfilePromptAnswerLength / $maximumProfilePromptAnswerLength',
    );
    expect(counter, findsOneWidget);
    final answerBottom = tester.getBottomLeft(_inlinePromptEditableText()).dy;
    final counterTop = tester.getTopLeft(counter).dy;
    expect(answerBottom, lessThan(counterTop));
    expect(find.byKey(const ValueKey('catch-field-cancel')), findsNothing);
    expect(find.byKey(const ValueKey('catch-field-done')), findsNothing);

    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields?['profilePrompts'], [
      containsPair('answer', 'a' * maximumProfilePromptAnswerLength),
    ]);
    expect(
      find.text(
        'Prompt must be $maximumProfilePromptAnswerLength characters or fewer',
      ),
      findsNothing,
    );
  });

  testWidgets('prompt edit collapses repeated empty lines when left', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.enterText(
      _inlinePromptEditableText(),
      'first\n\n\nsecond\n \n \nthird',
    );
    await tester.pump();

    await _blurPromptAnswer(tester);
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields?['profilePrompts'], [
      containsPair('answer', 'first\n\nsecond\n\nthird'),
    ]);
  });

  testWidgets('prompt answer shows saving then saved status after blur', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = Completer<void>();
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.enterText(_inlinePromptEditableText(), 'Updated bio');
    await _blurPromptAnswer(tester);

    expect(repository.updatedFields?['profilePrompts'], [
      containsPair('answer', 'Updated bio'),
    ]);
    expect(_inlinePromptEditableText(), findsOneWidget);
    expect(_promptAnswerSavingCount(0), 1);

    repository.updateCompleter!.complete();
    await _pumpProfileSheet(tester);

    expect(_promptAnswerSavingCount(0), 0);
    expect(find.byKey(const ValueKey('catch-field-saved')), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(_inlinePromptEditableText())
          .focusNode
          .hasFocus,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('words typed while others save stay, and try again sends them', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = Completer<void>();
    final user = buildUser(name: 'Asha Rao');
    await _pumpEditableProfileTab(tester, user, repository);

    await tester.enterText(_inlinePromptEditableText(), 'First words');
    await _blurPromptAnswer(tester);
    await tester.enterText(_inlinePromptEditableText(), 'Second words');
    await _blurPromptAnswer(tester);

    // The profile arrives with the first words while the second wait.
    final first = user.copyWith(
      profilePrompts: [
        user.profilePrompts.first.copyWith(answer: 'First words'),
      ],
    );
    repository.latestProfile = first;
    await tester.pumpWidget(_editableProfileTab(first, repository));
    repository.updateError = StateError('offline');
    repository.updateCompleter!.complete();
    await _pumpProfileSheet(tester);
    expect(find.text('Second words'), findsOneWidget);
    expect(find.text('Your answer wasn’t saved'), findsOneWidget);

    repository.updateError = null;
    await tester.tap(find.text('Try again'));
    await _pumpProfileSheet(tester);
    expect(repository.updatedFields?['profilePrompts'], [
      containsPair('answer', 'Second words'),
    ]);
  });

  testWidgets('an unanswered choice opens its list with nothing chosen', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    await _pumpEditableProfileTab(
      tester,
      buildUser(name: 'Asha Rao'),
      repository,
    );

    for (final (id, label) in _unansweredChoices) {
      await _openChoice(tester, id);
      expect(_inList(label), findsOneWidget, reason: id);
      expect(
        find.descendant(
          of: find.byType(CatchSheet),
          matching: find.byIcon(CatchIcons.check),
        ),
        findsNothing,
        reason: id,
      );
      Navigator.of(tester.element(find.byType(CatchSheet))).pop();
      await _pumpProfileSheet(tester);
    }
    expect(repository.updatedFields, isNull);
  });

  testWidgets('a prompt answer that did not save can be tried again', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateError = StateError('Save failed');
    final user = buildUser(name: 'Asha Rao').copyWith(
      profilePrompts: const [
        ProfilePromptAnswer(
          promptId: 'perfectRun',
          prompt: 'My perfect event',
          answer: 'Sunrise loop.',
        ),
      ],
    );
    repository.latestProfile = user;
    await _pumpEditableProfileTab(tester, user, repository);

    final answer = find.descendant(
      of: find.byKey(const ValueKey('profile-prompt-answer-0')),
      matching: find.byType(EditableText),
    );
    await _dragProfileTabUntilVisible(tester, answer);
    await tester.tap(answer);
    await tester.pump();
    await tester.enterText(answer, 'A loop that ends with idli.');
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpProfileSheet(tester);

    expect(find.text('Your answer wasn’t saved'), findsOneWidget);
    expect(repository.updateHistory, hasLength(1));

    repository.updateError = null;
    final retry = find.text('Try again');
    await tester.ensureVisible(retry);
    await tester.pump();
    await tester.tap(retry);
    await _pumpProfileSheet(tester);

    expect(find.text('Your answer wasn’t saved'), findsNothing);
    expect(repository.updateHistory, hasLength(2));
  });

  testWidgets('a photo that did not upload says so over the photos', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CatchPane(
            child: ProfilePhotosSection(
              state: SelfProfilePhotoGridState.fromProfile(
                user: buildUser(name: 'Asha Rao'),
                uploadState: PhotoUploadState(
                  uploadError: StateError('Upload failed'),
                ),
              ),
              onSlotTapped: (_) {},
              onReorderPhoto: (_, _) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Your photo wasn’t saved'), findsOneWidget);
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
  });

  testWidgets(
    'typed words save when the field is left, and a wrong one says so',
    (tester) async {
      final repository = FakeProfileEditUserProfileRepository();
      await _pumpEditableProfileTab(
        tester,
        buildUser(name: 'Asha Rao'),
        repository,
      );
      final email = _textOf('email');
      await _dragProfileTabUntilVisible(tester, email);

      await tester.enterText(email, 'not an address');
      expect(repository.updatedFields, isNull);
      await _leaveField(tester);
      expect(repository.updatedFields, isNull);
      expect(find.text('Enter a valid email'), findsOneWidget);

      await tester.enterText(email, ' hi@catch.app ');
      await _leaveField(tester);
      expect(repository.updatedFields, {'email': 'hi@catch.app'});
      expect(find.text('Enter a valid email'), findsNothing);

      final handle = _textOf('instagramHandle');
      await _dragProfileTabUntilVisible(tester, handle);
      await tester.enterText(handle, '@asha.runs');
      await _leaveField(tester);
      expect(repository.updatedFields, {'instagramHandle': 'asha.runs'});
      await tester.enterText(handle, '');
      await _leaveField(tester);
      expect(repository.updatedFields, {'instagramHandle': null});
    },
  );

  testWidgets('what is typed saves when the page is left', (tester) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Asha Rao');
    await _pumpEditableProfileTab(tester, user, repository);
    final company = _textOf('company');
    await _dragProfileTabUntilVisible(tester, company);
    final navigator = Navigator.of(tester.element(company));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: CatchPane(
              child: ProfileEditor(
                data: CatchData.ready(user),
                uploadState: const PhotoUploadState(),
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpProfileSheet(tester);
    final typed = _textOf('company');
    await tester.ensureVisible(typed);
    await tester.enterText(typed, 'Blue Kite');
    navigator.pop();
    await _pumpProfileSheet(tester);
    expect(repository.updatedFields, {'company': 'Blue Kite'});
  });

  testWidgets('a save that fails after the page closed is said over the app', (
    tester,
  ) async {
    final saving = Completer<void>();
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = saving;
    final user = buildUser(name: 'Asha Rao');
    await _pumpEditableProfileTab(tester, user, repository);
    await _openChoice(tester, 'education');
    await tester.tap(_inList(EducationLevel.highSchool.label));
    await _pumpProfileSheet(tester);
    final app = tester.element(find.byType(Navigator));
    unawaited(
      Navigator.of(app).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      ),
    );
    await _pumpProfileSheet(tester);
    expect(find.byType(ProfileEditor), findsNothing);

    saving.completeError(StateError('Save failed'));
    await tester.pump();
    final said = ProviderScope.containerOf(
      app,
    ).read(catchNoticeControllerProvider);
    expect(said.current?.title, 'Your answer wasn’t saved');
  });

  testWidgets('a pick saves at once, can be taken out, and goes back when it '
      'fails', (tester) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(
      name: 'Asha Rao',
    ).copyWith(education: EducationLevel.masters);
    await _pumpEditableProfileTab(tester, user, repository);
    Finder shown(EducationLevel level) => find.descendant(
      of: _choiceRow('education'),
      matching: find.text(level.label),
    );

    await _openChoice(tester, 'education');
    await tester.tap(_inList(EducationLevel.highSchool.label));
    await _pumpProfileSheet(tester);
    expect(repository.updatedFields, {'education': 'highSchool'});
    expect(shown(EducationLevel.highSchool), findsOneWidget);

    repository.updateError = StateError('Save failed');
    await tester.tap(
      find.descendant(
        of: _choiceRow('education'),
        matching: find.byType(IconButton),
      ),
    );
    await _pumpProfileSheet(tester);
    expect(repository.updatedFields, {'education': null});
    // What the profile has, until it says otherwise.
    expect(shown(EducationLevel.masters), findsOneWidget);
    expect(find.text('Your answer wasn’t saved'), findsOneWidget);

    repository.updateError = null;
    await tester.tap(find.text('Try again'));
    await _pumpProfileSheet(tester);
    expect(find.text('Your answer wasn’t saved'), findsNothing);
    expect(shown(EducationLevel.masters), findsNothing);
  });

  testWidgets('a city that is still to open shows, and can be taken out', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final city = defaultCityOptions.firstWhere(
      (city) => !city.profileSelectable,
    );
    await _pumpEditableProfileTab(
      tester,
      buildUser(name: 'Asha').copyWith(city: city.effectiveMarketId),
      repository,
    );
    final field = find.byKey(const ValueKey('profile-city'));
    await _dragProfileTabUntilVisible(tester, field);
    expect(
      find.descendant(of: field, matching: find.text(city.label)),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: field, matching: findByTooltip('Clear City')),
    );
    await _pumpProfileSheet(tester);
    expect(repository.updatedFields, {'city': null});
  });

  testWidgets('languages save as they are picked, down to none', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(
      name: 'Asha Rao',
    ).copyWith(languages: const [Language.english]);
    await _pumpEditableProfileTab(tester, user, repository);

    await _openChoice(tester, 'languages');
    await tester.tap(_inList(Language.hindi.label));
    await tester.pump();
    await tester.tap(_inList(Language.english.label));
    await tester.pump();
    await tester.tap(_inList(Language.hindi.label));
    await _pumpProfileSheet(tester);
    expect(
      [for (final fields in repository.updateHistory) fields['languages']],
      [
        ['english', 'hindi'],
        ['hindi'],
        <String>[],
      ],
    );
  });

  testWidgets('no answer of the profile says it is optional', (tester) async {
    await _pumpProfileTab(tester, buildUser(name: 'Asha Rao'));
    expect(find.textContaining('Optional'), findsNothing);
  });
}
