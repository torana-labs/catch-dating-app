import 'package:catch_events/domain/event_constraints.dart';
import 'package:catch_profiles/profiles.dart';

/// Hand-written derived behavior for [EventConstraints].
///
/// The data shape (minAge/maxAge/maxMen/maxWomen) is generated from
/// `contracts/shared/event_common.schema.json#/definitions/eventConstraints`
/// by `tool/contracts/generate_domain_classes.mjs`. Everything that is
/// computed from those fields lives here so the generated file stays a pure
/// data projection.
extension EventConstraintsBehavior on EventConstraints {
  /// Returns the gender-specific cap for [gender], or null if uncapped.
  int? maxForGender(Gender gender) => switch (gender) {
    Gender.man => maxMen,
    Gender.woman => maxWomen,
    _ => null,
  };
}
