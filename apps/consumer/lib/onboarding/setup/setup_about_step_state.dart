import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/user_profile.dart';

/// Setup step 2, About: gender, who they'd like to meet (private), one prompt
/// and Instagram.
///
/// Gender and who they'd like to meet are required; the prompt and Instagram
/// are optional. A completion visit (a cohort-balanced booking, or the social
/// profile) asks for the first two only and saves at once.
class SetupAboutState {
  const SetupAboutState({
    required this.completionOnly,
    required this.gender,
    required this.interestedIn,
    required this.isSaving,
    required this.saveError,
  });

  final bool completionOnly;
  final Gender? gender;
  final Set<Gender> interestedIn;
  final bool isSaving;
  final Object? saveError;

  /// The order setup shows genders in.
  static const genderOrder = [
    Gender.woman,
    Gender.man,
    Gender.nonBinary,
    Gender.other,
  ];

  bool get asksProfileDetails => !completionOnly;

  bool get missingGender => gender == null;

  bool get missingInterest => interestedIn.isEmpty;

  bool get canSubmit => !isSaving && !missingGender && !missingInterest;

  /// [interestedIn] in display order, for the controller.
  List<Gender> get orderedInterest =>
      List<Gender>.unmodifiable(genderOrder.where(interestedIn.contains));
}

/// How setup and the filters after an event name the people someone would
/// like to meet.
String interestedInLabel(AppLocalizations l10n, Gender gender) =>
    switch (gender) {
      Gender.woman => l10n.onboardingSetupAboutInterestWomen,
      Gender.man => l10n.onboardingSetupAboutInterestMen,
      Gender.nonBinary => l10n.onboardingSetupAboutInterestNonBinary,
      Gender.other => l10n.onboardingSetupAboutInterestAnother,
    };
