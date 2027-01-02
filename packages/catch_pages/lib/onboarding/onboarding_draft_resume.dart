import 'package:catch_kernel/country_markets.dart';
import 'package:catch_pages/onboarding/onboarding_profile_draft.dart';
import 'package:catch_pages/onboarding/onboarding_step.dart';
import 'package:catch_profiles/domain/user_profile.dart';

/// Draft step indices follow [OnboardingStep]; version 4 is setup's
/// three steps.
const onboardingDraftVersion = 4;

/// Maps a stored draft step from an older [draftVersion] onto today's steps.
int migrateOnboardingDraftStep(int storedStep, int draftVersion) {
  if (draftVersion >= onboardingDraftVersion) return storedStep;
  // Version 3 had a step of its own (3) for what people would go to, before
  // the city.
  if (draftVersion == 3) return storedStep > 3 ? storedStep - 1 : storedStep;
  // Version 0 stored the old 9-step indices with phone (1) and OTP (2);
  // version 1 removed them. Those land on welcome to re-enter auth.
  var step = storedStep;
  if (draftVersion == 0) {
    if (step <= 2) return 0;
    step -= 2;
  }
  // Versions 1 and 2: welcome(0), nameDob(1), genderInterest(2),
  // instagram(3), photos(4), prompts(5), runningPrefs(6). Instagram
  // moved onto About. The run preferences step
  // is gone, so a draft left there starts setup again.
  const steps = [0, 1, 2, 2, 4, 5];
  if (step < 0) return 0;
  if (step >= steps.length) return OnboardingStep.you.index;
  return steps[step];
}

/// A standard visit resumes inside setup; a draft left on a completion gate
/// starts setup again from its first step.
OnboardingStep setupStepForDraft(OnboardingStep draftStep) {
  if (draftStep == OnboardingStep.welcome || draftStep.isSetupStep) {
    return draftStep;
  }
  return OnboardingStep.you;
}

/// The draft an existing profile resumes from.
OnboardingProfileDraft onboardingDraftFromUserProfile(
  UserProfile userProfile, {
  required String authPhoneNumber,
  required String fallbackCountryCode,
}) {
  final phoneNumber = authPhoneNumber.trim().isNotEmpty
      ? authPhoneNumber.trim()
      : userProfile.phoneNumber.trim();
  final countryCode = dialCodeFromPhoneNumber(
    phoneNumber,
    fallback: fallbackCountryCode,
  );
  final nameParts = userProfile.name.trim().split(RegExp(r'\s+'));
  final firstName = userProfile.firstName.trim().isNotEmpty
      ? userProfile.firstName.trim()
      : nameParts.firstOrNull ?? '';
  final lastName = userProfile.lastName.trim().isNotEmpty
      ? userProfile.lastName.trim()
      : nameParts.length > 1
      ? nameParts.skip(1).join(' ')
      : '';
  return OnboardingProfileDraft(
    firstName: firstName,
    lastName: lastName,
    dateOfBirth: userProfile.dateOfBirth,
    phoneNumber: stripCountryCode(phoneNumber, countryCode),
    countryCode: countryCode,
    gender: userProfile.gender,
    interestedInGenders: userProfile.interestedInGenders,
    instagramHandle: userProfile.instagramHandle,
    profilePrompts: userProfile.profilePrompts,
  );
}

String stripCountryCode(String phoneNumber, String countryCode) {
  if (phoneNumber.startsWith(countryCode)) {
    return phoneNumber.substring(countryCode.length);
  }
  return phoneNumber;
}

/// The longest supported dial code [phoneNumber] starts with, else [fallback].
String dialCodeFromPhoneNumber(String phoneNumber, {required String fallback}) {
  final normalized = phoneNumber.trim();
  final sortedDialCodes =
      supportedCountryMarkets.map((market) => market.dialCode).toList()
        ..sort((a, b) => b.length.compareTo(a.length));
  for (final dialCode in sortedDialCodes) {
    if (normalized.startsWith(dialCode)) return dialCode;
  }
  return fallback;
}
