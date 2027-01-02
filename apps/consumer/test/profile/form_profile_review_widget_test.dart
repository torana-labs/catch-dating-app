import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_consumer_app/profile/form_profile_photo_field.dart';
import 'package:catch_consumer_app/profile/form_profile_review_screen.dart';
import 'package:catch_consumer_app/profile/form_profiles_controller.dart';
import 'package:catch_consumer_app/profile/form_profiles_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_profiles/domain/form_profile_photo_preview.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/form_profile_review_fixture.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _captureKey = ValueKey('form-profile-capture');
FormProfileReview _review({String birthday = '1994-06-15'}) => reviewFixture(
  current: {
    'displayName': 'Sara Demo',
    'dateOfBirth': birthday,
    'gender': 'woman',
  },
  fields: [
    FormProfileField(
      questionId: 'occupation',
      destination: FormProfileDestination.catchProfile,
      canonicalFieldId: 'occupation',
      label: 'What do you do?',
      kind: 'shortText',
      value: 'Founder',
    ),
    FormProfileField(
      questionId: 'cocktail',
      destination: FormProfileDestination.organizerCard,
      canonicalFieldId: null,
      label: 'Your favorite cocktail',
      kind: 'shortText',
      value: 'Margarita',
    ),
  ],
);

void main() {
  setUpAll(loadCatchTestFonts);
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('owned photo can be reviewed before selection $dark $scale', (
        tester,
      ) async {
        final photo = FormProfilePhotoPreview(
          bytes: repoFile(
            'test/goldens/fixtures/portrait.jpg',
          ).readAsBytesSync(),
          width: 160,
          height: 200,
        );
        final review = reviewFixture(
          current: _review().currentProfile,
          fields: [
            FormProfileField(
              questionId: 'photo',
              destination: FormProfileDestination.catchProfile,
              canonicalFieldId: 'profilePhoto',
              label: 'Your photo',
              kind: 'file',
              value: const ['asset'],
            ),
          ],
        );
        final container = ProviderContainer(
          overrides: [
            formProfilePhotoPreviewProvider(
              'response',
              'photo',
              'asset',
            ).overrideWith((ref) async => photo),
          ],
        );
        addTearDown(container.dispose);
        await _pump(
          tester,
          UncontrolledProviderScope(
            container: container,
            child: FormProfileReviewPageBody(
              review: review,
              onSave: (_) {},
              onReload: () {},
            ),
          ),
          dark: dark,
          scale: scale,
        );
        await tester.runAsync(() async {
          await precacheImage(
            MemoryImage(photo.bytes),
            tester.element(find.byType(FormProfilePhotoSelectionField)),
          );
        });
        await pumpFeatureUi(tester);
        await tester.ensureVisible(find.byType(FormProfilePhotoSelectionField));
        await pumpFeatureUi(tester);
        _readable(tester);
        await _capture(tester, 'photo-${dark ? 'dark' : 'light'}-$scale');
      });
      testWidgets('review and private card have no clipped copy $dark $scale', (
        tester,
      ) async {
        await _pump(
          tester,
          FormProfileReviewPageBody(
            review: _review(),
            onSave: (_) {},
            onReload: () {},
          ),
          dark: dark,
          scale: scale,
        );
        _readable(tester);
        await _capture(tester, 'review-${dark ? 'dark' : 'light'}-$scale');
        await tester.ensureVisible(find.byKey(const ValueKey('keep-cocktail')));
        await pumpFeatureUi(tester);
        _readable(tester);
        await _capture(tester, 'card-${dark ? 'dark' : 'light'}-$scale');
      });
    }
  }
  testWidgets(
    'save requires acknowledgement; selection and edits reset it; retry keeps request ID',
    (tester) async {
      final saved = <ClaimParticipantFormProfileCallableRequest>[];
      await _pump(
        tester,
        FormProfileReviewPageBody(
          review: _review(),
          onSave: saved.add,
          onReload: () {},
        ),
      );
      CatchButton saveButton() => tester.widget<CatchButton>(
        find.byKey(const ValueKey('save-form-profile')),
      );
      expect(saveButton().onPressed, isNull);
      await _toggle(tester, 'use-occupation');
      await _toggle(tester, 'keep-cocktail');
      await _toggle(tester, 'confirm-form-profile');
      await tester.tap(find.text('Save these details'));
      await pumpFeatureUi(tester);
      expect(saved, hasLength(1));
      expect(saved.single.profile['occupation'], 'Founder');
      expect(saved.single.selectedQuestionIds, ['cocktail', 'occupation']);
      expect(saved.single.profile.containsKey('cocktail'), false);
      await tester.tap(find.text('Save these details'));
      await pumpFeatureUi(tester);
      expect(saved.last.requestId, saved.first.requestId);
      await _toggle(tester, 'keep-cocktail');
      expect(saveButton().onPressed, isNull);
      await _toggle(tester, 'confirm-form-profile');
      await tester.tap(find.text('Save these details'));
      expect(saved.last.requestId, isNot(saved.first.requestId));
      expect(saved.last.selectedQuestionIds, ['occupation']);
    },
  );
  testWidgets('a missing basic is named where it is, and nothing is sent', (
    tester,
  ) async {
    final saved = <ClaimParticipantFormProfileCallableRequest>[];
    await _pump(
      tester,
      FormProfileReviewPageBody(
        review: reviewFixture(
          current: {'displayName': 'Sara Demo', 'dateOfBirth': '1994-06-15'},
        ),
        onSave: saved.add,
        onReload: () {},
      ),
    );
    expect(find.textContaining('15 Jun 1994'), findsOneWidget);
    await _toggle(tester, 'confirm-form-profile');
    await tester.tap(find.text('Save these details'));
    await pumpFeatureUi(tester);
    expect(saved, isEmpty);
    final gender = tester.widget<CatchChoiceField<String>>(
      find.byKey(const ValueKey('edit-gender')),
    );
    expect(gender.error, isNotNull);
  });
  testWidgets('a wrong answer says what is wrong in its own words', (
    tester,
  ) async {
    final saved = <ClaimParticipantFormProfileCallableRequest>[];
    await _pump(
      tester,
      FormProfileReviewPageBody(
        review: reviewFixture(
          current: {
            'displayName': 'Sara Demo',
            'dateOfBirth': '2020-06-15',
            'gender': 'woman',
          },
          fields: _review().fields,
        ),
        onSave: saved.add,
        onReload: () {},
      ),
    );
    await _toggle(tester, 'use-occupation');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('edit-occupation')),
        matching: find.byType(EditableText),
      ),
      '',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await pumpFeatureUi(tester);
    await _toggle(tester, 'confirm-form-profile');
    await tester.tap(find.text('Save these details'));
    await pumpFeatureUi(tester);
    expect(saved, isEmpty);
    expect(find.text('Add or check this answer.'), findsOneWidget);
    expect(find.textContaining('is required'), findsNothing);
  });
  for (final (answer, message) in [
    ('1994-02-31', 'Add or check this answer.'),
    ('2024-06-15', 'You must be 18 or older.'),
  ]) {
    testWidgets('a date of birth of $answer is not saved', (tester) async {
      final saved = <ClaimParticipantFormProfileCallableRequest>[];
      await _pump(
        tester,
        FormProfileReviewPageBody(
          review: _review(birthday: answer),
          onSave: saved.add,
          onReload: () {},
        ),
      );
      await _toggle(tester, 'use-occupation');
      await _toggle(tester, 'confirm-form-profile');
      await tester.tap(find.text('Save these details'));
      await pumpFeatureUi(tester);
      expect(saved, isEmpty);
      final field = tester.widget<CatchDateField>(
        find.byKey(const ValueKey('edit-dateOfBirth')),
      );
      expect(field.error, message);
    });
  }
  testWidgets('rows show who each form went to and whether it is reviewed', (
    tester,
  ) async {
    final opened = <String>[];
    await _pump(
      tester,
      _formsScreen(
        CatchAsyncState.data(
          FormProfilesState(
            page: FormProfilePage(
              items: [
                FormProfileSummary(
                  responseId: 'saved',
                  organizerId: 'rsvp',
                  formTitle: 'Community introduction',
                  organizerName: 'RSVP Demo',
                  submittedAt: DateTime(2026, 9, 22),
                  claimedAt: DateTime(2026, 9, 22),
                  cardFieldCount: 2,
                ),
                FormProfileSummary(
                  responseId: 'pending',
                  organizerId: 'rsvp',
                  formTitle: 'Weekend application',
                  organizerName: 'RSVP Demo',
                  submittedAt: DateTime(2026, 9, 23),
                  claimedAt: null,
                  cardFieldCount: 0,
                ),
              ],
              nextCursor: null,
            ),
          ),
        ),
        onOpen: opened.add,
      ),
    );
    expect(find.text('Your forms'), findsOneWidget);
    expect(find.text('To review'), findsOneWidget);
    expect(find.textContaining('RSVP Demo · sent 23 Sep'), findsOneWidget);
    expect(
      find.textContaining('2 answers saved to your private card'),
      findsOneWidget,
    );
    // Newest first, whatever order the page arrived in.
    expect(
      tester.getTopLeft(find.text('Weekend application')).dy,
      lessThan(tester.getTopLeft(find.text('Community introduction')).dy),
    );
    for (final id in ['pending', 'saved']) {
      await tester.tap(find.byKey(ValueKey('form-profile-$id')));
      await pumpFeatureUi(tester);
    }
    expect(opened, ['pending', 'saved']);
  });
  testWidgets(
    'empty scanned page can load more without claiming no forms exist',
    (tester) async {
      var loaded = false;
      await _pump(
        tester,
        _formsScreen(
          CatchAsyncState.data(
            FormProfilesState(
              page: FormProfilePage(items: const [], nextCursor: 'withdrawn'),
            ),
          ),
          onLoadMore: () => loaded = true,
        ),
      );
      expect(find.text('No forms yet'), findsNothing);
      await tester.tap(find.text('Show more forms'));
      expect(loaded, true);
    },
  );
  testWidgets('a failed next page keeps the forms and says so in its row', (
    tester,
  ) async {
    var tries = 0;
    await _pump(
      tester,
      _formsScreen(
        CatchAsyncState.data(
          FormProfilesState(
            page: FormProfilePage(items: const [], nextCursor: 'next'),
            error: StateError('synthetic'),
          ),
        ),
        onLoadMore: () => tries++,
      ),
    );
    expect(find.byType(CatchErrorState), findsNothing);
    expect(find.text('Load more'), findsNothing);
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(tries, 1);
  });
  testWidgets('an empty list says so', (tester) async {
    await _pump(
      tester,
      _formsScreen(
        CatchAsyncState.data(
          FormProfilesState(
            page: FormProfilePage(items: const [], nextCursor: null),
          ),
        ),
      ),
    );
    expect(find.text('No forms yet'), findsOneWidget);
  });
}

Widget _formsScreen(
  CatchAsyncState<FormProfilesState> forms, {
  ValueChanged<String>? onOpen,
  VoidCallback? onLoadMore,
}) => CatchScreen(
  topBar: const CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: 'Your forms',
    back: CatchTopBarBack(label: 'Back'),
  ),
  body: FormProfilesBody(
    forms: forms,
    onOpen: onOpen ?? (_) {},
    onFindEvents: () {},
    onLoadMore: onLoadMore ?? () {},
    onRetry: () {},
  ),
);

Future<void> _toggle(WidgetTester tester, String key) async {
  final field = find.byKey(ValueKey(key));
  await tester.ensureVisible(field);
  await pumpFeatureUi(tester);
  final toggle = find.descendant(
    of: field,
    matching: find.byType(CatchToggleInput),
  );
  expect(toggle, findsOneWidget);
  await tester.tap(toggle);
  await pumpFeatureUi(tester);
}

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _captureKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark : AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: CatchRoot(child: body),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void _readable(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    expect(
      paragraph.didExceedMaxLines,
      false,
      reason: paragraph.text.toPlainText(),
    );
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final directory = Platform.environment['CATCH_FORM_PROFILE_CAPTURE_DIR'];
  if (directory == null) return;
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(_captureKey))
        .toImage();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(directory).create(recursive: true);
      await File(
        '$directory/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}
