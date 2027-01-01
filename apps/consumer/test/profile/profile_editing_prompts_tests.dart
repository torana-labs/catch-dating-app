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
                user: user,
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
    expect(_profileInfoTile('Pace range'), findsNothing);
    expect(find.text('Lifestyle'), findsOneWidget);
    expect(_profileInfoTile(_perfectRunPromptTitle), findsOneWidget);

    final photosSection = find.ancestor(
      of: find.byType(PhotoGrid),
      matching: find.byType(CatchSection),
    );
    _expectPhotosUnderPlainTitle(tester, photosSection);
  });

  testWidgets('Profile photo skeleton keeps the loaded title and gap', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _profileWidgetHarness(
        const Padding(
          padding: CatchInsets.content,
          child: ProfilePhotosSkeletonSection(),
        ),
      ),
    );

    _expectPhotosUnderPlainTitle(
      tester,
      find.byType(CatchSection),
      left: CatchInsets.content.left,
    );
  });

  testWidgets('ProfileTab rows start and end on the margin of their box', (
    tester,
  ) async {
    final user = buildUser(name: 'Suvrat Garg');
    await _pumpProfileTab(tester, user);

    final displayNameTile = _profileInfoTile('Display name');
    expect(displayNameTile, findsOneWidget);

    final rowRect = tester.getRect(displayNameTile);
    const edge = CatchSpacing.screenPx + CatchSpacing.s4;
    expect(rowRect.left, edge);
    expect(rowRect.right, 390 - edge);

    final leadingIcon = find
        .descendant(of: displayNameTile, matching: find.byType(Icon))
        .first;
    expect(tester.getRect(leadingIcon).left, edge);
  });

  testWidgets('direct text Saved state survives an equal profile refresh', (
    tester,
  ) async {
    final repository = FakeProfileEditUserProfileRepository();
    final user = buildUser(
      name: 'Suvrat Garg',
      firstName: 'Suvrat',
      lastName: 'Garg',
      displayName: 'Suvrat',
    );
    await _pumpEditableProfileTab(tester, user, repository);

    final displayNameTile = _profileInfoTile('Display name');
    await tester.tap(displayNameTile);
    await _pumpProfileSheet(tester);
    await tester.enterText(_editableTextForProfileField('Display name'), 'S.');
    await tester.pump();
    await _tapInlineDone(tester);
    await _pumpProfileSheet(tester);

    Finder savedStatus() => find.descendant(
      of: displayNameTile,
      matching: find.byKey(const ValueKey('catch-field-saved')),
    );
    expect(savedStatus(), findsOneWidget);

    final refreshed = user.copyWith(displayName: 'S.');
    repository.latestProfile = refreshed;
    await tester.pumpWidget(_editableProfileTab(refreshed, repository));
    await tester.pump();

    expect(savedStatus(), findsOneWidget);
  });

  testWidgets('profile inline drawers animate open and closed', (tester) async {
    final user = buildUser(name: 'Suvrat Garg').copyWith(height: 172);
    await _pumpProfileTab(tester, user);

    final heightTile = _profileInfoTile('Height');
    await _dragProfileTabUntilVisible(tester, heightTile);
    // Let the drag's scroll come to rest before measuring the tile.
    await pumpFeatureUi(tester);
    final collapsedTop = tester.getTopLeft(heightTile).dy;
    final collapsedHeight = tester.getSize(heightTile).height;
    await tester.tap(heightTile);
    await tester.pump();
    await pumpFeatureUiFor(
      tester,
      Duration(milliseconds: CatchFieldTokens.reveal.inMilliseconds ~/ 2),
    );
    final openingHeight = tester.getSize(heightTile).height;
    expect(openingHeight, greaterThan(collapsedHeight));
    expect(tester.getTopLeft(heightTile).dy, closeTo(collapsedTop, 0.1));

    await pumpFeatureUiFor(
      tester,
      Duration(milliseconds: CatchFieldTokens.reveal.inMilliseconds ~/ 2),
    );
    final expandedHeight = tester.getSize(heightTile).height;
    expect(openingHeight, lessThan(expandedHeight));

    expect(findByTooltip('Increase height'), findsOneWidget);
    expect(find.byKey(const ValueKey('catch-field-done')), findsOneWidget);
    expect(
      find.descendant(
        of: heightTile,
        matching: find.textContaining('Optional'),
      ),
      findsNothing,
    );
    expect(find.text('Cancel'), findsOneWidget);

    await _tapInlineCancel(tester);
    await pumpFeatureUiFor(
      tester,
      Duration(milliseconds: CatchFieldTokens.reveal.inMilliseconds ~/ 2),
    );
    final closingHeight = tester.getSize(heightTile).height;
    expect(closingHeight, greaterThan(collapsedHeight));
    expect(closingHeight, lessThan(expandedHeight));

    await pumpFeatureUiFor(
      tester,
      Duration(milliseconds: CatchFieldTokens.reveal.inMilliseconds ~/ 2),
    );

    expect(findByTooltip('Increase height'), findsNothing);
    expect(tester.getSize(heightTile).height, closeTo(collapsedHeight, 0.1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('choice tiles keep their controls through the close animation', (
    tester,
  ) async {
    var open = true;

    await tester.pumpWidget(
      _profileWidgetHarness(
        StatefulBuilder(
          builder: (context, setState) => ProfileSingleEnumRow<EducationLevel>(
            saver: _unusedProfileSaver,
            icon: CatchIcons.education,
            label: 'Education',
            contract: CatchContractConstraints.updateUserProfilePatchEducation,
            contractValue: (value) => value.name,
            values: EducationLevel.values,
            value: EducationLevel.masters,
            fieldName: 'education',
            patchForValue: (value) => UpdateUserProfilePatch(education: value),
            isExpanded: open,
            onTap: () => setState(() => open = !open),
            onSaved: () => setState(() => open = false),
            onCancel: () => setState(() => open = false),
          ),
        ),
      ),
    );

    expect(_catchChip(EducationLevel.masters.label), findsOneWidget);
    await _tapInlineCancel(tester);
    await pumpFeatureUiFor(
      tester,
      Duration(milliseconds: CatchFieldTokens.reveal.inMilliseconds ~/ 2),
    );

    expect(_catchChip(EducationLevel.masters.label), findsOneWidget);

    await pumpFeatureUiFor(
      tester,
      Duration(milliseconds: CatchFieldTokens.reveal.inMilliseconds ~/ 2),
    );
    expect(_catchChip(EducationLevel.masters.label), findsNothing);
  });

  testWidgets('equal profile refresh preserves a multi-choice draft', (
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

    await tester.tap(_catchChip(Language.hindi.label));
    await _pumpProfileSheet(tester);
    expect(
      tester.widget<CatchChip>(_catchChip(Language.hindi.label)).selected,
      isTrue,
    );

    final refreshed = user.copyWith(languages: [Language.english]);
    await tester.pumpWidget(_editableProfileTab(refreshed, repository));
    await _pumpProfileSheet(tester);

    expect(
      tester.widget<CatchChip>(_catchChip(Language.hindi.label)).selected,
      isTrue,
    );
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
    final answerField = tester.widget<CatchField>(_promptAnswerField(0));
    expect(answerField.title, 'Answer');
    expect(answerField.keyboardType, TextInputType.multiline);
    expect(answerField.textInputAction, TextInputAction.newline);
    expect(answerField.maxLines, isNull);
    expect(answerField.minLines, 1);
    expect(answerField.maxLength, maximumProfilePromptAnswerLength);
    expect(answerField.inputFormatters, hasLength(1));

    await tester.tap(question);
    await _pumpProfileSheet(tester);
    expect(_promptInList(_perfectRunPromptTitle), findsOneWidget);
    await tester.tap(_promptInList(alternatePrompt.title));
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
    await tester.tap(_promptInList(alternatePrompt.title));
    await _pumpProfileSheet(tester);
    expect(_promptQuestion(tester, 0), alternatePrompt.id);

    repository.updateCompleter!.completeError(StateError('offline'));
    await _pumpProfileSheet(tester);

    final question = tester.widget<CatchChoiceField<String>>(
      _promptQuestionField(0),
    );
    expect(question.value, user.profilePrompts.first.promptId);
    expect(question.error, isNotEmpty);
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
    await tester.tap(_promptInList(alternatePrompt.title));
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
        find.byType(ProfileInlinePromptEntryEditor),
        findsNWidgets(maxProfilePromptAnswers),
      );
      for (var index = 0; index < maxProfilePromptAnswers; index++) {
        expect(
          find.byKey(ValueKey('profile-prompt-card-$index')),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(const ValueKey('inline-profilePrompt-3-entry-editor')),
        findsNothing,
      );
    },
  );
}
