import 'package:catch_kernel/country_markets.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'onboarding_draft.freezed.dart';
part 'onboarding_draft.g.dart';

@freezed
abstract class OnboardingDraft with _$OnboardingDraft {
  const OnboardingDraft._();

  const factory OnboardingDraft({
    required int step,
    @Default(0) int draftVersion,
    @Default('') String firstName,
    @Default('') String lastName,
    @NullableTimestampConverter() DateTime? dateOfBirth,
    @Default('') String phoneNumber,
    @Default(defaultCountryDialCode) String countryCode,
    Gender? gender,
    @Default([]) List<Gender> interestedInGenders,
    String? instagramHandle,
    @Default([]) List<ProfilePromptAnswer> profilePrompts,

    /// What they'd go to and when they're usually free, by the names setup
    /// gives them.
    @Default([]) List<String> formats,
    @Default([]) List<String> freeTimes,

    /// The market they picked; null for somewhere else or not picked yet.
    String? city,
    @Default(true) bool ticketReminders,
    @Default(false) bool followedOrganizerUpdates,
  }) = _OnboardingDraft;

  factory OnboardingDraft.fromJson(Map<String, dynamic> json) =>
      _$OnboardingDraftFromJson(json);
}
