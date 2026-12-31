import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_platform/schema_contracts/generated/profile_requirements.g.dart';
import 'package:catch_profiles/profiles.dart';

extension EventProfileRequirements on Event {
  bool get requiresAgeDetails =>
      constraints.minAge > unrestrictedEventMinimumAge ||
      constraints.maxAge < openEndedEventMaximumAge;

  /// A limit for women or for men asks a guest for their gender alone.
  bool get requiresGenderDetails {
    final admission = effectiveEventPolicy.admissionPolicy;
    return admission.format == EventAdmissionFormat.fixedCohortCaps ||
        admission.cohortCapacityLimits.isNotEmpty;
  }

  bool get requiresCohortDetails {
    final policy = effectiveEventPolicy;
    final admission = policy.admissionPolicy;
    return admission.balancedRatioPolicy != null ||
        admission.format == EventAdmissionFormat.balancedRatio ||
        policy.pricingPolicy.cohortAdjustments.isNotEmpty ||
        policy.pricingPolicy.demandPricingRules.isNotEmpty;
  }

  bool hasRequiredProfileDetails(UserProfile user, DateTime now) =>
      user.hasBookingReadyIdentityOn(
        now,
        ageRestricted: requiresAgeDetails,
        genderRestricted: requiresGenderDetails,
        cohortRestricted: requiresCohortDetails,
      );
}
