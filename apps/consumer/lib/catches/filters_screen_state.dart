import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:material_ui/material_ui.dart' show RangeValues;

class FiltersPreferencesState {
  const FiltersPreferencesState({
    required this.user,
    required this.savedAgeRange,
    required this.savedInterestedIn,
    required this.content,
    required this.applyEnabled,
  });

  factory FiltersPreferencesState.fromProfile({
    required UserProfile user,
    RangeValues? draftAgeRange,
    Set<Gender>? draftInterestedIn,
    required bool saving,
  }) {
    final savedAgeRange = filtersAgeRangeValues(user);
    final savedInterestedIn = user.interestedInGenders.toSet();
    final content = FiltersBodyState(
      ageRange: draftAgeRange ?? savedAgeRange,
      interestedIn: draftInterestedIn ?? savedInterestedIn,
    );

    return FiltersPreferencesState(
      user: user,
      savedAgeRange: savedAgeRange,
      savedInterestedIn: savedInterestedIn,
      content: content,
      applyEnabled: !saving,
    );
  }

  final UserProfile user;
  final RangeValues savedAgeRange;
  final Set<Gender> savedInterestedIn;
  final FiltersBodyState content;
  final bool applyEnabled;

  FiltersSaveRequest get saveRequest {
    return FiltersSaveRequest(
      uid: user.uid,
      minAgePreference: content.ageRange.start.round(),
      maxAgePreference: preferredMatchAgeStorageValue(
        content.ageRange.end.round(),
      ),
      interestedInGenderNames: [
        for (final gender in content.interestedIn) gender.name,
      ],
    );
  }
}

class FiltersBodyState {
  const FiltersBodyState({required this.ageRange, required this.interestedIn});

  /// Stand-in choices for the page while it loads.
  static const sample = FiltersBodyState(
    ageRange: RangeValues(18, 40),
    interestedIn: {},
  );

  final RangeValues ageRange;
  final Set<Gender> interestedIn;
}

class FiltersSaveRequest {
  const FiltersSaveRequest({
    required this.uid,
    required this.minAgePreference,
    required this.maxAgePreference,
    required this.interestedInGenderNames,
  });

  final String uid;
  final int minAgePreference;
  final int maxAgePreference;
  final List<String> interestedInGenderNames;
}

RangeValues filtersAgeRangeValues(UserProfile user) {
  final range = normalizeAgePreferenceRange(
    minAgePreference: user.minAgePreference,
    maxAgePreference: user.maxAgePreference,
  );
  return RangeValues(
    range.minAge.toDouble(),
    range.maxAge
        .clamp(minimumProfileAge, preferredMatchAgeOpenEndedDisplayAge)
        .toDouble(),
  );
}
