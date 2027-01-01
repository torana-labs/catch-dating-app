import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_city_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_you_step.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_you_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_profiles/data/onboarding_draft_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ProviderContainer> accountContainer(
  FakeOnboardingUserProfileRepository profiles,
) async {
  final auth = FakeAuthRepository()
    ..currentUserValue = TestUser(
      uid: 'runner-1',
      phoneNumber: '+919876543210',
    );
  final container = createOnboardingTestContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      uidProvider.overrideWith((ref) => Stream.value('runner-1')),
      watchUserProfileProvider.overrideWith(
        (ref) => Stream.value(profiles.currentUser),
      ),
      userProfileRepositoryProvider.overrideWith((ref) => profiles),
      onboardingDraftRepositoryProvider.overrideWithValue(
        FakeOnboardingDraftRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  await primeOnboardingAsyncProviders(container);
  return container;
}

/// A setup step's frame outside the onboarding screen.
SetupStepFrame testFrame(OnboardingStep step) => const SetupStepFrame(
  topBar: OnboardingTopBarState(
    title: 'Setup',
    subtitle: null,
    stepNumber: 1,
    stepTotal: 4,
    canGoBack: false,
  ),
  onBack: null,
);

void main() {
  for (final birthday in <DateTime?>[
    null,
    DateTime(DateTime.now().year - 12),
  ]) {
    test(
      'account saves a single name and optional birthday $birthday',
      () async {
        final profiles = FakeOnboardingUserProfileRepository();
        final container = await accountContainer(profiles);
        final controller = container.read(
          onboardingControllerProvider.notifier,
        );
        await controller.initStep();
        controller.setNameDob(
          firstName: 'Asha',
          lastName: '',
          dateOfBirth: birthday,
          phoneNumber: '9876543210',
          countryCode: '+91',
        );
        await controller.saveProfile();
        final saved = profiles.lastSavedUser!;
        expect(saved.name, 'Asha');
        expect(saved.phoneNumber, '+919876543210');
        expect(saved.dateOfBirth, birthday);
        expect(saved.gender, isNull);
        expect(saved.interestedInGenders, isEmpty);
        expect(saved.profilePhotos, isEmpty);
        expect(saved.profileComplete, isFalse);
        expect(saved.prefsShowOnMap, isFalse);
        expect(saved.prefsNewCatches, isFalse);
        expect(saved.prefsWeeklyDigest, isFalse);
      },
    );
  }

  test('account switch rejects a stale profile draft before writing', () async {
    final profiles = FakeOnboardingUserProfileRepository();
    final container = await accountContainer(profiles);
    final controller = container.read(onboardingControllerProvider.notifier);
    await controller.initStep();
    controller.setNameDob(
      firstName: 'Asha',
      lastName: '',
      dateOfBirth: null,
      phoneNumber: '9876543210',
      countryCode: '+91',
    );
    (container.read(authRepositoryProvider) as FakeAuthRepository)
        .currentUserValue = TestUser(
      uid: 'other-account',
      phoneNumber: '+919111111111',
    );
    await expectLater(
      controller.saveProfile(),
      throwsA(isA<SignInRequiredException>()),
    );
    expect(profiles.lastSavedUser, isNull);
  });

  test('social entry asks for missing birthday before photos', () async {
    final profiles = FakeOnboardingUserProfileRepository(
      currentUser: buildUser().copyWith(
        dateOfBirth: null,
        gender: null,
        interestedInGenders: [],
        profileComplete: false,
      ),
    );
    final container = await accountContainer(profiles);
    await container
        .read(onboardingControllerProvider.notifier)
        .initStep(profileCompletionOnly: true);
    expect(
      container.read(onboardingControllerProvider).step,
      OnboardingStep.you,
    );
  });

  test('social identity patches preserve the existing rich account', () async {
    final original = buildUser().copyWith(
      gender: null,
      interestedInGenders: [],
      profileComplete: false,
      email: 'asha@example.com',
      occupation: 'Designer',
      prefsWeeklyDigest: true,
    );
    final profiles = FakeOnboardingUserProfileRepository(currentUser: original);
    final container = await accountContainer(profiles);
    final controller = container.read(onboardingControllerProvider.notifier);
    await controller.initStep(profileCompletionOnly: true);
    expect(
      container.read(onboardingControllerProvider).step,
      OnboardingStep.about,
    );
    controller.setGenderInterest(
      gender: Gender.woman,
      interestedInGenders: [Gender.man],
    );
    await controller.saveProfile(socialIdentityOnly: true);
    expect(profiles.lastPatch!.keys.toSet(), {'gender', 'interestedInGenders'});
    expect(
      profiles.currentUser,
      original.copyWith(
        gender: Gender.woman,
        interestedInGenders: [Gender.man],
      ),
    );
    expect(
      container.read(onboardingControllerProvider).step,
      OnboardingStep.photos,
    );
  });

  test('social identity rejects a missing or underage birthday', () async {
    for (final birthday in <DateTime?>[
      null,
      DateTime(DateTime.now().year - 12),
    ]) {
      final profiles = FakeOnboardingUserProfileRepository(
        currentUser: buildUser().copyWith(dateOfBirth: birthday),
      );
      final container = await accountContainer(profiles);
      final controller = container.read(onboardingControllerProvider.notifier);
      await controller.initStep(profileCompletionOnly: true);
      await expectLater(
        controller.saveProfile(socialIdentityOnly: true),
        throwsA(isA<ValidationException>()),
      );
      expect(profiles.lastPatch, isNull);
    }
  });

  test('birthday form policy follows the requested capability', () {
    SetupYouState state({
      required bool completion,
      List<String>? requirements,
      DateTime? birthday,
    }) => SetupYouState.fromDraft(
      l10n: AppLocalizationsEn(),
      completionOnly: completion,
      eventRequirements: requirements,
      isSaving: false,
      saveErrorMessage: null,
      dateOfBirth: birthday,
      today: DateTime(2026, 10, 19),
    );
    // Setup asks every new account for a birthday, at any age.
    expect(state(completion: false).validateDateOfBirth(), isNotNull);
    expect(
      state(completion: false, birthday: DateTime(2014)).validateDateOfBirth(),
      isNull,
    );
    expect(
      state(completion: false, birthday: DateTime(2027)).validateDateOfBirth(),
      isNotNull,
    );
    // The social profile keeps its minimum age.
    expect(state(completion: true).validateDateOfBirth(), isNotNull);
    expect(
      state(completion: true, birthday: DateTime(2014)).validateDateOfBirth(),
      isNotNull,
    );
    // A cohort-only booking never asks for a birthday.
    expect(
      state(
        completion: true,
        requirements: ['cohortRestricted'],
      ).validateDateOfBirth(),
      isNull,
    );
  });

  testWidgets('setup creates the account from the city step', (tester) async {
    final profiles = FakeOnboardingUserProfileRepository();
    final container = (await tester.runAsync(
      () => accountContainer(profiles),
    ))!;
    final controller = container.read(onboardingControllerProvider.notifier);
    await controller.initStep();
    controller.setNameDob(
      firstName: 'Asha',
      lastName: '',
      dateOfBirth: DateTime(1998, 2, 3),
      phoneNumber: '9876543210',
      countryCode: '+91',
    );
    await pumpOnboardingPage(
      tester,
      container: container,
      child: SetupCityStepBody(frame: testFrame(OnboardingStep.city)),
    );
    await tester.tap(find.byKey(OnboardingFormKeys.skip));
    await pumpOnboardingUi(tester);
    final saved = profiles.lastSavedUser!;
    expect(saved.name, 'Asha');
    expect(saved.dateOfBirth, DateTime(1998, 2, 3));
    expect(saved.city, isNull);
    expect(saved.prefsEventReminders, isTrue);
    expect(saved.prefsOrganizerUpdates, isFalse);
  });

  test(
    'event birthday completion preserves a minimal profile without social questions',
    () async {
      final original = buildUser().copyWith(
        dateOfBirth: null,
        gender: null,
        interestedInGenders: [],
        profileComplete: false,
      );
      final profiles = FakeOnboardingUserProfileRepository(
        currentUser: original,
      );
      final container = await accountContainer(profiles);
      final controller = container.read(onboardingControllerProvider.notifier);
      const requirements = ['ageRestricted'];
      await controller.initStep(
        profileCompletionOnly: true,
        eventRequirements: requirements,
      );
      expect(
        container.read(onboardingControllerProvider).step,
        OnboardingStep.you,
      );
      final draft = container.read(onboardingControllerProvider);
      final birthday = DateTime(DateTime.now().year - 14);
      controller.setNameDob(
        firstName: draft.firstName,
        lastName: draft.lastName,
        phoneNumber: draft.phoneNumber,
        countryCode: draft.countryCode,
        dateOfBirth: birthday,
      );
      await controller.saveProfile(
        socialIdentityOnly: true,
        eventRequirements: requirements,
      );
      expect(profiles.lastPatch!.keys, ['dateOfBirth']);
      expect(profiles.currentUser, original.copyWith(dateOfBirth: birthday));
      expect(
        container.read(onboardingControllerProvider).step,
        isNot(OnboardingStep.photos),
      );
    },
  );

  test(
    'cohort-only event completion does not request or write a birthday',
    () async {
      final original = buildUser().copyWith(
        dateOfBirth: null,
        gender: null,
        interestedInGenders: [],
        profileComplete: false,
      );
      final profiles = FakeOnboardingUserProfileRepository(
        currentUser: original,
      );
      final container = await accountContainer(profiles);
      final controller = container.read(onboardingControllerProvider.notifier);
      const requirements = ['cohortRestricted'];
      await controller.initStep(
        profileCompletionOnly: true,
        eventRequirements: requirements,
      );
      expect(
        container.read(onboardingControllerProvider).step,
        OnboardingStep.about,
      );
      controller.setGenderInterest(
        gender: Gender.woman,
        interestedInGenders: [Gender.man],
      );
      await controller.saveProfile(
        socialIdentityOnly: true,
        eventRequirements: requirements,
      );
      expect(profiles.lastPatch!.keys.toSet(), {
        'gender',
        'interestedInGenders',
      });
      expect(profiles.currentUser?.dateOfBirth, isNull);
      expect(profiles.currentUser?.profileComplete, isFalse);
    },
  );

  test(
    'event completion resumes booking without requiring social readiness',
    () {
      final minimal = buildUser().copyWith(
        dateOfBirth: null,
        gender: null,
        interestedInGenders: [],
        profileComplete: false,
      );
      const destination = '/organizers/organizer-1/events/event-1';
      final location = profileCompletionLocation(
        from: destination,
        eventRequirements: ['ageRestricted'],
      );
      String? redirect(AsyncValue<UserProfile?> profile, {String? target}) {
        final uri = Uri.parse(target ?? location);
        return appRedirect(
          uidAsync: const AsyncData('runner-1'),
          userProfileAsync: profile,
          hasPendingAuthVerification: false,
          matchedLocation: uri.path,
          uri: uri,
        );
      }

      expect(redirect(AsyncData(minimal)), isNull);
      expect(
        redirect(AsyncData(minimal.copyWith(dateOfBirth: DateTime(2014)))),
        destination,
      );
      final accountStep = Uri.parse(redirect(const AsyncData(null))!);
      expect(accountStep.path, '/onboarding');
      expect(accountStep.queryParameters['intent'], isNull);
      expect(accountStep.queryParameters['from'], destination);
      final recovery = Uri.parse(
        redirect(AsyncError(StateError('offline'), StackTrace.empty))!,
      );
      expect(recovery.queryParameters['from'], destination);
      expect(recovery.queryParameters['eventRequirements'], 'ageRestricted');
      expect(
        redirect(AsyncData(minimal), target: recovery.toString()),
        location,
      );
      expect(
        redirect(
          AsyncData(minimal),
          target: profileCompletionLocation(from: '/catches/event-1'),
        ),
        isNull,
      );
    },
  );

  test('a completion visit keeps what it is for through a slow start', () {
    String? redirect(AsyncValue<UserProfile?> profile, String target) {
      final uri = Uri.parse(target);
      return appRedirect(
        uidAsync: const AsyncData('runner-1'),
        userProfileAsync: profile,
        hasPendingAuthVerification: false,
        matchedLocation: uri.path,
        uri: uri,
      );
    }

    const page = '/organizers/organizer-1/events/event-1';
    for (final reason in ProfileCompletionReason.values) {
      final visit = profileCompletionLocation(from: page, reason: reason);
      final loading = redirect(const AsyncLoading(), visit)!;
      final unfinished = AsyncData(buildUser());
      expect(redirect(unfinished, loading), visit);
      expect(redirect(unfinished, visit), isNull);
      expect(redirect(AsyncData(buildSocialReadyUser()), visit), page);

      final l10n = AppLocalizationsEn();
      final copy = OnboardingStep.photos.headerCopy(
        l10n: l10n,
        profileCompletionOnly: true,
        completionReason: profileCompletionReasonFromUri(Uri.parse(visit)),
      );
      expect(copy.title, l10n.onboardingFinishProfileFirstTitle);
      expect(copy.subtitle, switch (reason) {
        ProfileCompletionReason.review => l10n.onboardingFinishProfileToReview,
        ProfileCompletionReason.message =>
          l10n.onboardingFinishProfileToMessage,
      });
    }
  });

  // One and two digits for the day: the page checks the day, not its text.
  for (final birthday in [DateTime(2014, 1, 3), DateTime(2014, 10, 21)]) {
    testWidgets(
      'age-only event form saves a birthday on day ${birthday.day} and omits '
      'name and matching questions',
      (tester) async {
        final profiles = FakeOnboardingUserProfileRepository(
          currentUser: buildUser().copyWith(
            dateOfBirth: null,
            gender: null,
            interestedInGenders: [],
            profileComplete: false,
          ),
        );
        final container = (await tester.runAsync(
          () => accountContainer(profiles),
        ))!;
        final controller = container.read(
          onboardingControllerProvider.notifier,
        );
        await controller.initStep(
          profileCompletionOnly: true,
          eventRequirements: ['ageRestricted'],
        );
        final draft = container.read(onboardingControllerProvider);
        controller.setNameDob(
          firstName: draft.firstName,
          lastName: draft.lastName,
          phoneNumber: draft.phoneNumber,
          countryCode: draft.countryCode,
          dateOfBirth: birthday,
        );
        await pumpOnboardingPage(
          tester,
          container: container,
          child: SetupYouStepBody(
            frame: testFrame(OnboardingStep.you),
            completionOnly: true,
            eventRequirements: const ['ageRestricted'],
          ),
        );
        await tester.tap(find.byKey(OnboardingFormKeys.next));
        await pumpOnboardingUi(tester);
        expect(profiles.lastPatch!.keys, ['dateOfBirth']);
        expect(find.text('Please select your gender'), findsNothing);
        expect(find.text('First name'), findsNothing);
      },
    );
  }

  testWidgets('an account saves once, and a failed save can be tried again', (
    tester,
  ) async {
    final profiles = GatedAccountRepository();
    final container = (await tester.runAsync(
      () => accountContainer(profiles),
    ))!;
    final controller = container.read(onboardingControllerProvider.notifier);
    await controller.initStep();
    controller.setNameDob(
      firstName: 'Asha',
      lastName: '',
      dateOfBirth: null,
      phoneNumber: '9876543210',
      countryCode: '+91',
    );
    await pumpOnboardingPage(
      tester,
      container: container,
      child: SetupCityStepBody(frame: testFrame(OnboardingStep.city)),
    );
    await tester.tap(find.byKey(OnboardingFormKeys.skip));
    await pumpOnboardingUi(tester);
    expect(profiles.calls, 1);
    await tester.tap(find.byKey(OnboardingFormKeys.skip));
    await pumpOnboardingUi(tester);
    expect(profiles.calls, 1);
    controller.setNameDob(
      firstName: 'Changed',
      lastName: '',
      dateOfBirth: null,
      phoneNumber: '9876543210',
      countryCode: '+91',
    );
    expect(container.read(onboardingControllerProvider).firstName, 'Asha');
    profiles.gate.completeError(const ValidationException('Please try again.'));
    await pumpOnboardingUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(
      tester.widget<CatchButton>(find.byKey(OnboardingFormKeys.skip)).onPressed,
      isNotNull,
    );
  });
}

class GatedAccountRepository extends FakeOnboardingUserProfileRepository {
  final gate = Completer<void>();
  int calls = 0;
  @override
  Future<void> setUserProfile({required UserProfile userProfile}) async {
    calls++;
    await gate.future;
    await super.setUserProfile(userProfile: userProfile);
  }
}
