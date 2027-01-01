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

    final promptEditor = find.byKey(
      const ValueKey('inline-profilePrompt-2-entry-editor'),
    );
    await _dragProfileTabUntilVisible(tester, promptEditor);
    tester.widget<ProfileInlinePromptEntryEditor>(promptEditor).onTap();
    await tester.pump();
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
    expect(find.byKey(const ValueKey('profile-prompt-add-3')), findsNothing);
  });

  testWidgets('inline email edit uses the email keyboard', (tester) async {
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpProfileTab(tester, user);

    final emailTile = _profileInfoTile('Email');
    await _dragProfileTabUntilVisible(tester, emailTile);
    await tester.tap(emailTile);
    await _pumpProfileSheet(tester);

    final field = tester.widget<CatchField>(_profileInfoTile('Email'));
    expect(field.keyboardType, TextInputType.emailAddress);
    expect(field.autofillHints, contains(AutofillHints.email));
  });

  testWidgets('inline email edit keeps row geometry stable and actions close', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    final emailTile = _profileInfoTile('Email');
    await _dragProfileTabUntilVisible(tester, emailTile);
    final collapsedTileHeight = tester.getSize(emailTile).height;

    await tester.tap(emailTile);
    await _pumpProfileSheet(tester);
    await tester.enterText(
      _editableTextForProfileField('Email'),
      'hi@catch.app',
    );
    await tester.pump();
    await _tapInlineDone(tester);
    await _pumpProfileSheet(tester);

    final expandedTileHeight = tester.getSize(emailTile).height;

    expect(repository.updatedFields, {'email': 'hi@catch.app'});
    expect(expandedTileHeight, closeTo(collapsedTileHeight, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('height inline edit uses bounded plus-minus controls', (
    tester,
  ) async {
    final user = buildUser(name: 'Suvrat Garg').copyWith(height: 172);
    await _pumpProfileTab(tester, user);

    final heightTile = _profileInfoTile('Height');
    await _dragProfileTabUntilVisible(tester, heightTile);
    await tester.tap(heightTile);
    await _pumpProfileSheet(tester);

    expect(tester.widget<CatchField>(heightTile).isOptional, isTrue);
    expect(find.text('172 cm'), findsNWidgets(2));
    expect(find.text('120-220 cm'), findsNothing);
    expect(findByTooltip('Decrease height'), findsOneWidget);
    expect(findByTooltip('Increase height'), findsOneWidget);
    expect(find.byKey(const ValueKey('catch-field-done')), findsOneWidget);

    await tester.tap(findByTooltip('Increase height'));
    await tester.pump();

    expect(find.text('172 cm'), findsNothing);
    expect(find.text('173 cm'), findsNWidgets(2));

    await _tapInlineDone(tester);
    await _pumpProfileSheet(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('height edit waits for save before closing', (tester) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = Completer<void>();
    final user = buildUser(name: 'Suvrat Garg').copyWith(height: 172);
    await _pumpEditableProfileTab(tester, user, repository);

    final heightTile = _profileInfoTile('Height');
    await _dragProfileTabUntilVisible(tester, heightTile);
    await tester.tap(heightTile);
    await _pumpProfileSheet(tester);

    await tester.tap(findByTooltip('Increase height'));
    await tester.pump();
    await _tapInlineDone(tester);
    await tester.pump();

    expect(repository.updatedFields, {'height': 173});
    expect(findByTooltip('Increase height'), findsOneWidget);
    expect(_loadingCatchButtonCount(tester), 1);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CatchLoadingIndicator &&
            widget.variant == CatchLoadingIndicatorVariant.inline,
      ),
      findsOneWidget,
    );

    repository.updateCompleter!.complete();
    await _pumpProfileSheet(tester);

    expect(findByTooltip('Increase height'), findsNothing);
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
    expect(
      find.byKey(const ValueKey('profile-prompt-not-saved-0')),
      findsOneWidget,
    );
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

  testWidgets('prompt edit collapses repeated empty lines while typing', (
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

    final editableText = tester.widget<EditableText>(
      _inlinePromptEditableText(),
    );
    expect(editableText.controller.text, 'first\n\nsecond\n\nthird');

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
    expect(tester.widget<CatchField>(_promptAnswerField(0)).readOnly, isTrue);

    repository.updateCompleter!.complete();
    await _pumpProfileSheet(tester);

    expect(_promptAnswerSavingCount(0), 0);
    expect(find.byKey(const ValueKey('catch-field-saved')), findsOneWidget);
    expect(tester.widget<CatchField>(_promptAnswerField(0)).readOnly, isFalse);
    expect(
      tester
          .widget<EditableText>(_inlinePromptEditableText())
          .focusNode
          .hasFocus,
      isFalse,
    );
    expect(tester.takeException(), isNull);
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
      expect(_inList('Clear'), findsNothing, reason: id);
      Navigator.of(tester.element(find.byType(CatchSheet))).pop();
      await _pumpProfileSheet(tester);
    }
    expect(repository.updatedFields, isNull);
  });

  testWidgets('a picked answer saves at once and shows in its row', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateCompleter = Completer<void>();
    await _pumpEditableProfileTab(
      tester,
      buildUser(name: 'Asha Rao'),
      repository,
    );

    final picked = EducationLevel.values.first;
    await _openChoice(tester, 'education');
    await tester.tap(_inList(picked.label));
    await _pumpProfileSheet(tester);

    expect(find.byType(CatchSheet), findsNothing);
    expect(repository.updatedFields, {'education': picked.name});
    final row = _choiceRow('education');
    expect(
      find.descendant(of: row, matching: find.text(picked.label)),
      findsOneWidget,
    );
    final spinner = find.descendant(
      of: row,
      matching: find.byKey(const ValueKey('catch-field-spinner')),
    );
    expect(spinner, findsOneWidget);

    repository.updateCompleter!.complete();
    await _pumpProfileSheet(tester);
    expect(spinner, findsNothing);
  });

  testWidgets('an answer can be cleared from its list', (tester) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(
      name: 'Asha Rao',
    ).copyWith(education: EducationLevel.highSchool);
    await _pumpEditableProfileTab(tester, user, repository);

    await _openChoice(tester, 'education');
    await tester.tap(_inList('Clear'));
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields, {'education': null});
    await pumpFeatureUiFor(tester, CatchFieldTokens.savedStatusHold * 2);
    final row = _choiceRow('education');
    expect(
      find.descendant(of: row, matching: find.text('Add education')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: row,
        matching: find.text(EducationLevel.highSchool.label),
      ),
      findsNothing,
    );
  });

  testWidgets('a long list keeps Clear in sight, under the chosen answer', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Asha Rao').copyWith(city: 'mumbai');
    await _pumpEditableProfileTab(tester, user, repository);

    await _openChoice(tester, 'city');
    expect(find.byType(CatchSearchField), findsOneWidget);
    expect(
      tester.getTopLeft(_inList('Clear')).dy,
      greaterThan(tester.getTopLeft(_inList('Mumbai')).dy),
    );
    await tester.tap(_inList('Clear'));
    await _pumpProfileSheet(tester);
    expect(repository.updatedFields, hasLength(1));
    expect(repository.updatedFields, containsPair('city', isNull));
  });

  testWidgets('an answer that fails to save goes back and says why', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository()
      ..updateError = StateError('Save failed');
    final user = buildUser(
      name: 'Asha Rao',
    ).copyWith(education: EducationLevel.masters);
    await _pumpEditableProfileTab(tester, user, repository);

    await _openChoice(tester, 'education');
    await tester.tap(_inList(EducationLevel.highSchool.label));
    await _pumpProfileSheet(tester);

    final row = _choiceRow('education');
    for (final text in [
      EducationLevel.masters.label,
      'Something went wrong. Try again.',
    ]) {
      expect(
        find.descendant(of: row, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
  });

  testWidgets(
    'languages can clear the last value, without saying it is optional',
    (tester) async {
      final repository = FakeProfileEditUserProfileRepository();
      final user = buildUser(
        name: 'Suvrat Garg',
      ).copyWith(languages: const [Language.english]);
      await _pumpEditableProfileTab(tester, user, repository);

      final languagesTile = _profileInfoTile('Languages');
      await _dragProfileTabUntilVisible(tester, languagesTile);
      await tester.tap(languagesTile);
      await _pumpProfileSheet(tester);

      expect(
        find.descendant(
          of: languagesTile,
          matching: find.textContaining('Optional'),
        ),
        findsNothing,
      );
      await tester.tap(_catchChip(Language.english.label));
      await _pumpProfileSheet(tester);
      expect(
        tester.widget<CatchChip>(_catchChip(Language.english.label)).selected,
        isFalse,
      );

      await _tapInlineDone(tester);
      await _pumpProfileSheet(tester);

      expect(repository.updatedFields, {'languages': <String>[]});
    },
  );

  testWidgets('multi-choice selected chips move into the row value slot', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(
      name: 'Suvrat Garg',
    ).copyWith(languages: [Language.english]);
    await _pumpEditableProfileTab(tester, user, repository);

    final languagesTile = _profileInfoTile('Languages');
    await _dragProfileTabUntilVisible(tester, languagesTile);
    await tester.tap(languagesTile);
    await _pumpProfileSheet(tester);

    expect(_catchChip(Language.english.label), findsOneWidget);
    final selectedLanguageChip = tester.widget<CatchChip>(
      _catchChip(Language.english.label),
    );
    expect(selectedLanguageChip.selected, isTrue);
    expect(selectedLanguageChip.mode, CatchChipMode.multiple);
    // A selected chip shows by its fill, with no tick.
    expect(
      find.descendant(
        of: _catchChip(Language.english.label),
        matching: find.byIcon(CatchIcons.check),
      ),
      findsNothing,
    );

    await tester.tap(_catchChip(Language.english.label));
    await _pumpProfileSheet(tester);

    expect(_catchChip(Language.english.label), findsOneWidget);
    expect(
      tester.widget<CatchChip>(_catchChip(Language.english.label)).selected,
      isFalse,
    );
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

  testWidgets('multi-choice edit saves before closing', (tester) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpEditableProfileTab(tester, user, repository);

    final languagesTile = _profileInfoTile('Languages');
    await _dragProfileTabUntilVisible(tester, languagesTile);
    await tester.tap(languagesTile);
    await _pumpProfileSheet(tester);
    await tester.tap(_catchChip(Language.english.label));
    await _tapInlineDone(tester);
    await _pumpProfileSheet(tester);

    expect(repository.updatedFields, {
      'languages': [Language.english.name],
    });
    expect(_catchChip(Language.english.label), findsNothing);
  });
}
