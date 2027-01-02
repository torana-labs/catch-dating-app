import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/labelled.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/domain/user_profile.dart';

/// Editable review values, isolated from the immutable source submission.
class FormProfileDraft {
  FormProfileDraft(this.review)
    : profile = Map.of(review.currentProfile ?? {}),
      selected = {...review.selectedCardQuestionIds},
      linkedinUrl = review.currentLinkedinUrl;

  final FormProfileReview review;
  final Map<String, Object?> profile;
  final Set<String> selected;
  String? linkedinUrl;
  bool confirmed = false;

  static const requiredKeys = {'displayName', 'dateOfBirth', 'gender'};

  /// The answers that hold several values.
  static const severalKeys = {'languages', 'interestedInGenders'};

  /// Where an answer lives in the draft: its profile path, or the LinkedIn
  /// address, which the profile keeps elsewhere.
  static String keyOf(FormProfileField field) =>
      field.definition?.privateProfilePath ?? field.canonicalFieldId!;

  Object? valueOf(String key) =>
      key == 'linkedinUrl' ? linkedinUrl : profile[key];

  /// Whether the details can't be saved while [key] is empty: the basics, and
  /// an answer picked for the profile.
  bool needs(String key) =>
      requiredKeys.contains(key) ||
      !severalKeys.contains(key) &&
          review.fields.any(
            (field) =>
                selected.contains(field.questionId) &&
                field.destination == FormProfileDestination.catchProfile &&
                !field.isProfilePhoto &&
                keyOf(field) == key,
          );

  /// The birthday, or null where there is none that exists: "1994-02-31"
  /// reads as a day in March, and nobody was born on it.
  DateTime? get birthday {
    final value = profile['dateOfBirth'];
    final date = value is String ? DateTime.tryParse(value) : null;
    return date?.toIso8601String().split('T').first == value ? date : null;
  }

  /// Whether [key] is needed and not a value that can be saved.
  bool misses(String key, {required DateTime now}) {
    if (!needs(key)) return false;
    final value = valueOf(key);
    if (key == 'dateOfBirth') {
      final date = birthday;
      return date == null || date.isAfter(latestAllowedDateOfBirth(today: now));
    }
    return switch (value) {
      null => true,
      final String text => text.trim().isEmpty,
      _ => false,
    };
  }

  /// Every shown detail that [misses] something.
  Iterable<String> missing({required DateTime now}) => {
    ...requiredKeys,
    for (final field in review.fields)
      if (selected.contains(field.questionId) &&
          field.destination == FormProfileDestination.catchProfile &&
          !field.isProfilePhoto)
        keyOf(field),
  }.where((key) => misses(key, now: now));

  bool canUse(FormProfileField field) {
    if (field.destination == FormProfileDestination.organizerCard) return true;
    if (field.isProfilePhoto) {
      return field.value is List<String> &&
          (field.value! as List<String>).length == 1;
    }
    final definition = field.definition;
    if (definition == null) return false;
    return definition.id == 'linkedinUrl' ||
        (definition.authority == 'privateProfile' &&
            definition.privateProfilePath != 'profilePhotos');
  }

  void select(FormProfileField field, bool keep) {
    if (!canUse(field)) return;
    confirmed = false;
    if (keep) {
      selected.add(field.questionId);
    } else {
      selected.remove(field.questionId);
    }
    if (field.destination == FormProfileDestination.organizerCard ||
        field.isProfilePhoto) {
      return;
    }
    if (field.canonicalFieldId == 'linkedinUrl') {
      linkedinUrl = keep ? field.value as String? : review.currentLinkedinUrl;
      return;
    }
    final key = field.definition!.privateProfilePath!;
    if (keep) {
      final value = normalizeValue(key, field.value, field.options);
      profile[key] = value;
    } else if (review.currentProfile?.containsKey(key) ?? false) {
      profile[key] = review.currentProfile![key];
    } else {
      profile.remove(key);
    }
  }

  void edit(String key, Object? value) {
    if (key == 'linkedinUrl') {
      linkedinUrl = value as String?;
    } else {
      profile[key] = value;
    }
    confirmed = false;
  }

  ClaimParticipantFormProfileCallableRequest request(String requestId) =>
      ClaimParticipantFormProfileCallableRequest(
        responseId: review.responseId,
        expectedProfileRevision: review.profileRevision,
        expectedIntakeRevision: review.intakeRevision,
        requestId: requestId,
        termsVersion: review.termsVersion,
        selectedQuestionIds: selected.toList()..sort(),
        profile: {
          for (final MapEntry(:key, :value) in profile.entries)
            key: value is String ? value.trim() : value,
        },
        reviewedLinkedinUrl:
            review.fields.any(
              (field) =>
                  selected.contains(field.questionId) &&
                  field.canonicalFieldId == 'linkedinUrl',
            )
            ? linkedinUrl?.trim()
            : null,
      );

  static Map<String, String> choices(String key) {
    final List<Enum> values = switch (key) {
      'gender' || 'interestedInGenders' => Gender.values,
      'education' => EducationLevel.values,
      'religion' => Religion.values,
      'languages' => Language.values,
      'relationshipGoal' => RelationshipGoal.values,
      'drinking' => DrinkingHabit.values,
      'smoking' => SmokingHabit.values,
      'workout' => WorkoutFrequency.values,
      'diet' => DietaryPreference.values,
      'children' => ChildrenStatus.values,
      _ => const [],
    };
    return {for (final value in values) value.name: (value as Labelled).label};
  }

  static Object? normalizeValue(
    String key,
    Object? value,
    Map<String, String> options,
  ) {
    final values = choices(key);
    String? choice(Object? source) {
      if (source is! String) return null;
      // A host may type either apostrophe in "Bachelor’s".
      final candidate = (options[source] ?? source)
          .trim()
          .toLowerCase()
          .replaceAll("'", '’');
      for (final entry in values.entries) {
        if (entry.key.toLowerCase() == source.trim().toLowerCase() ||
            entry.value.toLowerCase() == candidate) {
          return entry.key;
        }
      }
      return null;
    }

    if (key == 'languages' || key == 'interestedInGenders') {
      if (value is! List) return null;
      final normalized = value.map(choice).toList();
      return normalized.any((v) => v == null)
          ? null
          : normalized.cast<String>().toSet().toList();
    }
    if (values.isNotEmpty) return choice(value);
    if (key == 'height') {
      return value is num
          ? (value.isFinite && value == value.truncateToDouble()
                ? value.toInt()
                : null)
          : int.tryParse('$value');
    }
    if (key == 'city' && value is String) return _normalizeCity(value);
    return value is String ? value.trim() : null;
  }

  static String? _normalizeCity(String value) {
    final candidate = value.trim().toLowerCase();
    for (final city in defaultCityOptions) {
      if ([
        city.effectiveMarketId,
        city.label,
        city.name,
        ...city.aliases,
      ].any((v) => v.toLowerCase() == candidate)) {
        return city.effectiveMarketId;
      }
    }
    return RegExp(r'^[a-z]{2}-[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(candidate)
        ? candidate
        : null;
  }
}
