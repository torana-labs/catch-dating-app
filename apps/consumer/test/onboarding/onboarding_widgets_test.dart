import 'dart:async';
import 'dart:typed_data';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/onboarding_screen.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_photos_step_state.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_profile_prompts_step.dart';
import 'package:catch_consumer_app/onboarding/pages/onboarding_profile_prompts_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid_keys.dart';
import 'package:catch_consumer_app/profile/shared/photo_upload_controller.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/data/onboarding_draft_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

part 'onboarding_profile_prompts_tests.dart';

final _l10n = AppLocalizationsEn();

/// A step's frame outside the onboarding screen.
SetupStepFrame _frame(OnboardingStep step) => SetupStepFrame(
  topBar: OnboardingTopBarState(
    step: step,
    title: 'Step',
    subtitle: null,
    stepNumber: 1,
    stepTotal: 4,
    canGoBack: false,
  ),
  onBack: null,
);

void main() {
  group('OnboardingScreen', () {
    testWidgets('back returns a setup step to the one before it', (
      tester,
    ) async {
      final container = createOnboardingTestContainer();
      addTearDown(container.dispose);

      await pumpOnboardingScreen(
        tester,
        container: container,
        child: const OnboardingScreen(),
      );

      container
          .read(onboardingControllerProvider.notifier)
          .goToStep(OnboardingStep.likes);
      await pumpOnboardingUi(tester);

      expect(find.text('What would you go to?'), findsOneWidget);
      await tester.tap(findByTooltip('Back'));
      await pumpOnboardingUi(tester);

      expect(
        container.read(onboardingControllerProvider).step,
        OnboardingStep.about,
      );
      expect(find.text('A bit about you'), findsOneWidget);
    });

    testWidgets('each pick is kept as it is made, before Next', (tester) async {
      final drafts = FakeOnboardingDraftRepository();
      final container = createOnboardingTestContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('guest-1')),
          onboardingDraftRepositoryProvider.overrideWithValue(drafts),
        ],
      );
      addTearDown(container.dispose);
      container.listen(uidProvider, (_, _) {});
      await pumpOnboardingScreen(
        tester,
        container: container,
        child: const OnboardingScreen(),
      );
      container
          .read(onboardingControllerProvider.notifier)
          .goToStep(OnboardingStep.about);
      await pumpOnboardingUi(tester);
      await tester.enterText(
        find.descendant(
          of: find.byKey(OnboardingFormKeys.aboutYou),
          matching: find.byType(EditableText),
        ),
        'A long table',
      );
      await pumpOnboardingUi(tester);
      expect(drafts.draft!.profilePrompts.single.answer, 'A long table');

      container
          .read(onboardingControllerProvider.notifier)
          .goToStep(OnboardingStep.likes);
      await pumpOnboardingUi(tester);
      await tester.tap(find.text('Suppers'));
      await pumpOnboardingUi(tester);
      expect(drafts.draft!.step, OnboardingStep.likes.index);
      expect(drafts.draft!.formats, ['suppers']);
    });

    testWidgets('only the last name is optional, and Next says what is '
        'missing', (tester) async {
      final container = createOnboardingTestContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('guest-1')),
          onboardingDraftRepositoryProvider.overrideWithValue(
            FakeOnboardingDraftRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(uidProvider, (_, _) {});
      await pumpOnboardingScreen(
        tester,
        container: container,
        child: const OnboardingScreen(),
      );
      container
          .read(onboardingControllerProvider.notifier)
          .goToStep(OnboardingStep.you);
      await pumpOnboardingUi(tester);

      final optional = find.text(catchCopy(_l10n).field.label.optionalSuffix);
      expect(optional, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(OnboardingFormKeys.lastName),
          matching: optional,
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(OnboardingFormKeys.next));
      await pumpOnboardingUi(tester);
      expect(find.text('First name is required'), findsOneWidget);
      expect(
        container.read(onboardingControllerProvider).step,
        OnboardingStep.you,
      );

      await tester.enterText(
        find.descendant(
          of: find.byKey(OnboardingFormKeys.firstName),
          matching: find.byType(EditableText),
        ),
        'Asha',
      );
      await pumpOnboardingUi(tester);
      expect(find.text('First name is required'), findsNothing);
    });
  });

  group('OnboardingPhotosBody', () {
    test('state derives continue gating and photo slot intents', () {
      final onePhoto = buildUser(
        photoUrls: const ['assets/test/onboarding-photo-1.jpg'],
      ).effectiveProfilePhotos;
      final readyPhotos = buildUser(
        photoUrls: const [
          'assets/test/onboarding-photo-1.jpg',
          'assets/test/onboarding-photo-2.jpg',
        ],
      ).effectiveProfilePhotos;
      final editablePhotos = buildUser(
        photoUrls: const [
          'assets/test/onboarding-photo-1.jpg',
          'assets/test/onboarding-photo-2.jpg',
          'assets/test/onboarding-photo-3.jpg',
        ],
      ).effectiveProfilePhotos;

      final empty = OnboardingPhotosState.from(
        profilePhotos: const [],
        loadingIndices: const {},
        profileCompletionOnly: false,
      );
      expect(empty.canContinue, isFalse);
      expect(empty.continueHint(_l10n), 'Add 2 more photos to continue.');
      expect(
        empty.supportingCopy(_l10n),
        'A photo from an event helps people recognize you.',
      );

      final pending = OnboardingPhotosState.from(
        profilePhotos: onePhoto,
        loadingIndices: const {1},
        profileCompletionOnly: true,
      );
      expect(pending.canContinue, isFalse);
      expect(
        pending.continueHint(_l10n),
        'Wait for your photos to upload, then go on.',
      );
      expect(
        pending.supportingCopy(_l10n),
        'You only need photos to stay in touch after events.',
      );

      // A visit for a review says in its header what the photos are for.
      final forReview = OnboardingPhotosState.from(
        profilePhotos: const [],
        loadingIndices: const {},
        profileCompletionOnly: true,
        hasCompletionReason: true,
      );
      expect(forReview.supportingCopy(_l10n), isNull);

      final ready = OnboardingPhotosState.from(
        profilePhotos: readyPhotos,
        loadingIndices: const {},
        profileCompletionOnly: false,
      );
      expect(ready.canContinue, isTrue);
      expect(ready.continueHint(_l10n), isNull);
      expect(ready.slotIntent(0).photo, readyPhotos.first);
      expect(ready.slotIntent(0).canDelete, isFalse);

      final editable = OnboardingPhotosState.from(
        profilePhotos: editablePhotos,
        loadingIndices: const {},
        profileCompletionOnly: false,
      );
      expect(editable.slotIntent(0).canDelete, isTrue);
      expect(editable.slotIntent(3).photo, isNull);
    });

    testWidgets('provider-free step forwards typed photo actions', (
      tester,
    ) async {
      final state = OnboardingPhotosState.from(
        profilePhotos: const [],
        loadingIndices: const {},
        profileCompletionOnly: false,
      );
      var continueCount = 0;
      OnboardingPhotoSlotIntent? slotIntent;
      (int, int)? reorderIntent;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: OnboardingPhotosStep(
              frame: _frame(OnboardingStep.photos),
              state: state,
              callbacks: OnboardingPhotosCallbacks(
                onContinue: () => continueCount += 1,
                onSlotTapped: (intent) => slotIntent = intent,
                onReorderPhoto: (fromIndex, toIndex) {
                  reorderIntent = (fromIndex, toIndex);
                },
              ),
            ),
          ),
        ),
      );
      await pumpOnboardingUi(tester);

      await tester.tap(find.widgetWithText(CatchButton, 'Continue'));
      await tester.tap(find.byKey(PhotoGridKeys.slot(0)));
      await pumpOnboardingUi(tester);

      expect(continueCount, 1);
      expect(slotIntent?.index, 0);
      expect(slotIntent?.photo, isNull);
      expect(slotIntent?.canDelete, isFalse);
      expect(reorderIntent, isNull);
    });

    testWidgets(
      'explains why continue is disabled until enough photos are added',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1080, 2200);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final container = createOnboardingTestContainer(
          overrides: [
            watchUserProfileProvider.overrideWith(
              (ref) =>
                  Stream.value(buildUser().copyWith(profilePhotos: const [])),
            ),
          ],
        );
        addTearDown(container.dispose);

        await pumpOnboardingPage(
          tester,
          container: container,
          child: OnboardingPhotosBody(frame: _frame(OnboardingStep.photos)),
        );

        expect(find.text('Add 2 more photos to continue.'), findsOneWidget);
        expect(
          tester
              .widget<CatchButton>(find.widgetWithText(CatchButton, 'Continue'))
              .onPressed,
          isNull,
        );
      },
    );

    testWidgets('explains the catches gate in profile-completion mode', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1080, 2200);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = createOnboardingTestContainer(
        overrides: [
          watchUserProfileProvider.overrideWith(
            (ref) =>
                Stream.value(buildUser().copyWith(profilePhotos: const [])),
          ),
        ],
      );
      addTearDown(container.dispose);

      await pumpOnboardingPage(
        tester,
        container: container,
        child: OnboardingPhotosBody(
          frame: _frame(OnboardingStep.photos),
          profileCompletionOnly: true,
        ),
      );

      expect(
        find.text('You only need photos to stay in touch after events.'),
        findsOneWidget,
      );
    });

    testWidgets('surfaces upload failures from the photo upload controller', (
      tester,
    ) async {
      final user = buildUser().copyWith(profilePhotos: const []);
      final container = createOnboardingTestContainer(
        overrides: [
          uidProvider.overrideWithValue(AsyncData<String?>(user.uid)),
          watchUserProfileProvider.overrideWith((ref) => Stream.value(user)),
          userProfileRepositoryProvider.overrideWithValue(
            FakeOnboardingUserProfileRepository(currentUser: user),
          ),
          imageUploadRepositoryProvider.overrideWithValue(
            _FailingOnboardingImageUploadRepository(),
          ),
          errorLoggerProvider.overrideWithValue(_SilentOnboardingErrorLogger()),
        ],
      );
      addTearDown(container.dispose);

      await pumpOnboardingPage(
        tester,
        container: container,
        child: const _OnboardingUploadFailureSeeder(),
      );
      await pumpOnboardingUi(tester);
      await pumpOnboardingUi(tester);

      expect(find.text('Your photo didn’t upload. Try again.'), findsOneWidget);
      expect(
        container
            .read(photoUploadControllerProvider)
            .loadingIndices
            .contains(0),
        isFalse,
      );
    });
  });

  _registerProfilePromptsPageTests();
}

Finder _catchFieldChoiceIn(Key fieldKey, String label) {
  return find.descendant(
    of: find.byKey(fieldKey),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is CatchChip && widget.mode != null && widget.label == label,
    ),
  );
}

class _OnboardingUploadFailureSeeder extends ConsumerStatefulWidget {
  const _OnboardingUploadFailureSeeder();

  @override
  ConsumerState<_OnboardingUploadFailureSeeder> createState() =>
      _OnboardingUploadFailureSeederState();
}

class _OnboardingUploadFailureSeederState
    extends ConsumerState<_OnboardingUploadFailureSeeder> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      PhotoUploadController.uploadPhotoMutation.reset(ref);
      unawaited(
        PhotoUploadController.uploadPhotoMutation
            .run(ref, (tx) async {
              await tx
                  .get(photoUploadControllerProvider.notifier)
                  .savePhoto(index: 0, imageBytes: Uint8List(1));
            })
            .catchError((_) {}),
      );
    });
  }

  @override
  Widget build(BuildContext context) =>
      OnboardingPhotosBody(frame: _frame(OnboardingStep.photos));
}

class _FailingOnboardingImageUploadRepository extends Fake
    implements ImageUploadRepository {
  @override
  Future<XFile?> pickImage({
    ImageUploadPurpose purpose = ImageUploadPurpose.profilePhoto,
    int? imageQuality,
  }) async {
    return XFile('picked-onboarding-photo.jpg');
  }

  @override
  Future<UploadedImage> uploadUserProfilePhoto({
    required String uid,
    required int index,
    required XFile image,
    ValueChanged<ImageUploadProgress>? onProgress,
    ImageUploadCancellationToken? cancellationToken,
  }) async {
    throw obviousOfflineException();
  }
}

class _SilentOnboardingErrorLogger extends ErrorLogger {
  _SilentOnboardingErrorLogger()
    : super(crashReporter: null, shouldReportErrors: false);

  @override
  void log({
    required LogLevel level,
    required String message,
    Object? error,
    StackTrace? stackTrace,
    Map<String, String>? context,
  }) {}
}
