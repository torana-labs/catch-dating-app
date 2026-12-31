import 'dart:math' as math;

import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/structured_domain_copy.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/profiles.dart';

extension EventX on Event {
  ActivityKind get activityKind => eventFormat.activityKind;
  int get signedUpCount => bookedCount ?? 0;
  int get attendedCount => checkedInCount ?? 0;
  int get waitlistCount => waitlistedCount ?? 0;
  int get spotsRemaining => math.max(0, capacityLimit - signedUpCount);
  bool get isFull => signedUpCount >= capacityLimit;
  bool get isFree => priceInPaise == 0;
  bool get isCancelled => status == EventLifecycleStatus.cancelled;
  bool get isExternalCompanion => eventOrigin?.isExternal ?? false;
  bool get hasWebRuntime => runtimeAccess?.isJoinable ?? false;

  /// The host hides the price until Catch registration opens.
  bool get priceHiddenForGuests =>
      priceHiddenUntilBookingOpens && !publicRegistrationEnabled;

  /// Where guests buy tickets when the event sells them elsewhere; null for
  /// events sold on Catch, or a link that is not https.
  Uri? get externalBookingUri {
    final uri = Uri.tryParse(externalBooking?.url.trim() ?? '');
    return uri != null && uri.isScheme('https') && uri.host.isNotEmpty
        ? uri
        : null;
  }

  // The path parameters of the event detail routes.
  Map<String, String> get detailRouteParameters => {
    'organizerId': organizerId,
    'eventId': id,
  };
  Uri? runtimeJoinUri({String baseUrl = Brand.webOrigin}) {
    final runtimeId = runtimeAccess?.publicRuntimeId;
    if (runtimeId == null || runtimeId.isEmpty) return null;
    return Uri.parse(
      baseUrl,
    ).resolve('/join/${Uri.encodeComponent(runtimeId)}');
  }

  /// Has not started, so a guest can still book it.
  bool isUpcomingAt(DateTime now) => !isCancelled && startTime.isAfter(now);

  bool get hasExactStartingPoint =>
      effectiveStartingPointLat != null && effectiveStartingPointLng != null;

  EventMeetingLocation? get effectiveMeetingLocation =>
      meetingLocation ??
      eventMeetingLocationFromLegacy(
        name: meetingPoint,
        latitude: startingPointLat,
        longitude: startingPointLng,
        notes: locationDetails,
      );
  String get locationName => effectiveMeetingLocation?.name ?? meetingPoint;
  String? get locationNotes =>
      effectiveMeetingLocation?.notes ?? locationDetails;
  double? get effectiveStartingPointLat =>
      effectiveMeetingLocation?.latitude ?? startingPointLat;
  double? get effectiveStartingPointLng =>
      effectiveMeetingLocation?.longitude ?? startingPointLng;

  /// The stored policy. An event without one has no capacity and price terms
  /// yet (a private draft), so it reads as an open event at its draft terms.
  EventPolicyBundle get effectiveEventPolicy =>
      eventPolicy ??
      EventPolicyBundle.openEvent(
        capacityLimit: capacityLimit,
        basePriceInPaise: priceInPaise,
      );

  Map<String, int> get effectiveCohortCounts => cohortCounts;

  Map<String, int> get effectiveWaitlistedCohortCounts =>
      waitlistedCohortCounts;

  /// Places held by gender: booked, or kept for a pair deciding. Empty on the
  /// public copy, which says only [fullGenders].
  Map<String, int> get placesTakenByGender => {
    ...genderCounts,
    for (final MapEntry(:key, :value) in crossPathsPairHeldGenderCounts.entries)
      key: (genderCounts[key] ?? 0) + value,
  };

  /// Whether the limit for women or for men leaves a guest of [gender] no
  /// place, whoever they are interested in.
  bool isFullForGender(Gender? gender) {
    if (gender == null) return false;
    if (fullGenders.contains(gender.name)) return true;
    final limit = effectiveEventPolicy.admissionPolicy.genderCapacityLimit(
      gender,
    );
    return limit != null && (placesTakenByGender[gender.name] ?? 0) >= limit;
  }

  /// Places already held: booked, or kept for a pair deciding.
  int get _placesTaken => (bookedCount ?? 0) + crossPathsPairHeldCount;

  /// What the next guest is asked for, before any price for one group or for
  /// members. The public copy already carries it; a team member reads the
  /// starting price and works it out here.
  int get currentPriceInPaise =>
      priceInPaise +
      effectiveEventPolicy.pricingPolicy.fillIncreaseFor(_placesTaken).inPaise;

  /// Early-bird pricing is on, so guests can have paid different prices.
  bool get hasEarlyBirdPricing =>
      priceRisesAsPlacesFill != null || effectiveEventPolicy.usesFillPricing;

  /// The price can still go up as places fill.
  bool get priceCanStillRise {
    if (priceRisesAsPlacesFill case final rises?) return rises;
    final pricing = effectiveEventPolicy.pricingPolicy;
    return pricing.fillIncreaseFor(capacityLimit - 1).inPaise >
        pricing.fillIncreaseFor(_placesTaken).inPaise;
  }

  int priceInPaiseFor(UserProfile user) {
    final policy = effectiveEventPolicy;
    final attendee = EventAttendeeProfile.fromUserProfile(user);
    final cohort = policy.cohortResolver.resolve(attendee);
    return policy.pricingPolicy
        .quoteFor(
          cohort: cohort,
          roster: EventRosterSnapshot(
            bookedCountsByCohort: effectiveCohortCounts,
            bookedTotal: _placesTaken,
            waitlistedCountsByCohort: effectiveWaitlistedCohortCounts,
            crossPathsPairConfirmedCount: crossPathsPairConfirmedCount,
          ),
        )
        .finalAmount
        .inPaise;
  }

  String get title => eventDisplayTitle(
    name: name,
    startTime: startTime,
    eventFormat: eventFormat,
  );
}

/// An event's title: its authored name, else one derived from when it starts
/// and its format. Events and guest event cards share it.
String eventDisplayTitle({
  required String name,
  required DateTime startTime,
  required EventFormatSnapshot eventFormat,
}) {
  final authoredName = name.trim();
  if (authoredName.isNotEmpty) return authoredName;
  return eventLegacyDerivedTitle(
    startTime: startTime,
    eventFormat: eventFormat,
  );
}

/// The title of an event without an authored name.
String eventLegacyDerivedTitle({
  required DateTime startTime,
  required EventFormatSnapshot eventFormat,
}) {
  final weekday = AppTimeFormatters.longWeekday(startTime);
  final hour = startTime.hour;
  final period = hour < 12
      ? StructuredDomainCopy.eventTitleMorning
      : hour < 17
      ? StructuredDomainCopy.eventTitleAfternoon
      : StructuredDomainCopy.eventTitleEvening;
  // copy:allow-inline(Composes governed period copy with dynamic event data)
  return '$weekday $period ${eventFormat.eventTitleLabel}';
}

extension EventOriginX on EventOrigin {
  bool get isExternal => mode == EventOriginMode.externalCompanion;
}

extension EventRuntimeAccessX on EventRuntimeAccess {
  bool get isJoinable => enabled && publicRuntimeId != null;
}
