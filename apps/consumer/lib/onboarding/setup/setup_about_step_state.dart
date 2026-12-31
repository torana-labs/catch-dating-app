import 'package:catch_platform/schema_contracts/generated/profile_requirements.g.dart';
import 'package:catch_profiles/domain/user_profile.dart';

/// Setup step 2, About: gender, who they'd like to meet (private), one prompt
/// and Instagram.
///
/// Gender and who they'd like to meet are required; the prompt and Instagram
/// are optional. A completion visit (a cohort-balanced booking, or the social
/// profile) asks for the first two only and saves at once; a booking whose
/// event limits women or men asks for gender alone.
class SetupAboutState {
  const SetupAboutState({
    required this.completionOnly,
    required this.gender,
    required this.interestedIn,
    required this.isSaving,
    required this.saveErrorMessage,
    this.eventRequirements,
  });

  final bool completionOnly;
  final Gender? gender;
  final Set<Gender> interestedIn;
  final bool isSaving;
  final String? saveErrorMessage;

  /// What the event being booked needs, or null outside a booking.
  final List<String>? eventRequirements;

  /// The order setup shows genders in.
  static const genderOrder = [
    Gender.woman,
    Gender.man,
    Gender.nonBinary,
    Gender.other,
  ];

  bool get asksProfileDetails => !completionOnly;

  bool get missingGender => gender == null;

  /// Who a guest likes is private: a limit for women or men never needs it.
  bool get asksInterest =>
      eventRequirements == null ||
      eventRequirements!.any(
        (requirement) => eventProfileRequirements[requirement]!.contains(
          'interestedInGenders',
        ),
      );

  bool get missingInterest => asksInterest && interestedIn.isEmpty;

  bool get canSubmit => !isSaving && !missingGender && !missingInterest;

  /// [interestedIn] in display order, for the controller.
  List<Gender> get orderedInterest =>
      List<Gender>.unmodifiable(genderOrder.where(interestedIn.contains));
}
