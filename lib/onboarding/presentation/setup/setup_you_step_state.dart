import 'package:catch_dating_app/contexts/profiles/domain/profile_validation.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/profile_requirements.g.dart';
import 'package:flutter/material.dart';

/// Setup step 1, You: the name people see and the birthday.
///
/// In setup the birthday is required at any age: some events are 18+, and
/// only the age ever shows. A completion visit (a booking that needs the
/// birthday, or the social profile) asks for the birthday alone, with that
/// capability's own age rule.
class SetupYouState {
  const SetupYouState({
    required this.completionOnly,
    required this.eventRequirements,
    required this.isSaving,
    required this.saveErrorMessage,
    required this.dateOfBirth,
    required this.today,
    required this.datePickerTitle,
    required this.firstNameValidationLabel,
    required this.birthdayMissingMessage,
  });

  factory SetupYouState.fromDraft({
    required bool completionOnly,
    required List<String>? eventRequirements,
    required bool isSaving,
    required String? saveErrorMessage,
    required DateTime? dateOfBirth,
    required DateTime today,
    required AppLocalizations l10n,
  }) {
    return SetupYouState(
      completionOnly: completionOnly,
      eventRequirements: eventRequirements,
      isSaving: isSaving,
      saveErrorMessage: saveErrorMessage,
      dateOfBirth: dateOfBirth,
      today: today,
      datePickerTitle: l10n.onboardingSetupYouLabelBirthday,
      firstNameValidationLabel: l10n.onboardingSetupYouLabelFirstName,
      birthdayMissingMessage: l10n.onboardingSetupYouValidationBirthday,
    );
  }

  final bool completionOnly;
  final List<String>? eventRequirements;
  final bool isSaving;
  final String? saveErrorMessage;
  final DateTime? dateOfBirth;
  final DateTime today;
  final String datePickerTitle;
  final String firstNameValidationLabel;
  final String birthdayMissingMessage;

  /// Setup and the social profile need a birthday; a booking needs one only
  /// when its event is age-restricted.
  bool get birthdayRequired => eventRequirements != null
      ? eventRequirements!.any(
          (requirement) =>
              eventProfileRequirements[requirement]!.contains('dateOfBirth'),
        )
      : true;

  /// The social profile keeps its minimum age; setup and bookings take any.
  int get minimumAge =>
      completionOnly && eventRequirements == null ? minimumProfileAge : 0;

  bool get asksName => !completionOnly;

  int? get age =>
      dateOfBirth == null ? null : calculateAge(dateOfBirth!, today: today);

  SetupYouDatePickerRequest get datePickerRequest {
    final latest = latestAllowedDateOfBirth(
      today: today,
      minimumAge: minimumAge,
    );
    final current = dateOfBirth;
    return SetupYouDatePickerRequest(
      initialDate: current != null && !current.isAfter(latest)
          ? current
          : DateTime(2000),
      firstDate: DateTime(1920),
      lastDate: latest,
      title: datePickerTitle,
    );
  }

  String? validateFirstName(String? value) =>
      validateRequiredProfileName(value, label: firstNameValidationLabel);

  String? validateDateOfBirth() {
    if (birthdayRequired && dateOfBirth == null) return birthdayMissingMessage;
    if (minimumAge > 0) {
      return validateRequiredDateOfBirth(dateOfBirth, today: today);
    }
    return validateOptionalDateOfBirth(dateOfBirth, today: today);
  }

  static String formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '$day ${months[date.month - 1]} ${date.year}';
  }
}

class SetupYouDatePickerRequest {
  const SetupYouDatePickerRequest({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.title,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final String title;
}
