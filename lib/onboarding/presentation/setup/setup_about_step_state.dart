import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';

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
    required this.saveErrorMessage,
  });

  final bool completionOnly;
  final Gender? gender;
  final Set<Gender> interestedIn;
  final bool isSaving;
  final String? saveErrorMessage;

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
