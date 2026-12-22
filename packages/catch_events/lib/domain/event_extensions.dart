import 'dart:math' as math;

import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_constraints.dart';
import 'package:catch_events/domain/event_eligibility.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/event_service.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/structured_domain_copy.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/profiles.dart';

extension EventX on Event {
  double get distanceMiles => distanceKm * 0.621371;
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

  /// Belongs under "Coming up": it is still ahead or on now. The website's
  /// pages move an event to the past when it ends, not when it starts.
  bool isComingUpAt(DateTime now) => !isCancelled && !endTime.isBefore(now);
  bool get hasRequirements => constraints.hasRequirements;
  bool get hasExactStartingPoint =>
      effectiveStartingPointLat != null && effectiveStartingPointLng != null;
  String? get primaryPhotoUrl {
    if (eventPhotos.isNotEmpty) return eventPhotos.first.url;
    return photoUrl;
  }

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

  int priceInPaiseFor(UserProfile user) {
    final policy = effectiveEventPolicy;
    final attendee = EventAttendeeProfile.fromUserProfile(user);
    final cohort = policy.cohortResolver.resolve(attendee);
    return policy.pricingPolicy
        .quoteFor(
          cohort: cohort,
          roster: EventRosterSnapshot(
            bookedCountsByCohort: effectiveCohortCounts,
            bookedTotal: bookedCount,
            waitlistedCountsByCohort: effectiveWaitlistedCohortCounts,
            crossPathsPairConfirmedCount: crossPathsPairConfirmedCount,
          ),
        )
        .finalAmount
        .inPaise;
  }

  /// Returns fresh-viewer eligibility of [user] for this event.
  ///
  /// User-specific roster state lives in `eventBookings`, so callers that
  /// know the viewer's participation edge should prefer a view-model seam that
  /// combines the event and participation before rendering action state.
  @Deprecated('Use EventService.eligibilityFor instead')
  EventEligibility eligibilityFor(
    UserProfile user, {
    required DateTime now,
    bool hasValidInvite = false,
  }) {
    return EventService.eligibilityFor(
      this,
      user,
      now: now,
      hasValidInvite: hasValidInvite,
    );
  }

  /// Returns the fresh-viewer booking status for [user].
  ///
  /// Signed-up, waitlisted, and attended statuses require a `EventParticipation`
  /// edge and are intentionally resolved outside this model.
  EventSignUpStatus statusFor(
    UserProfile user, {
    required DateTime now,
    bool hasValidInvite = false,
  }) {
    return switch (EventService.eligibilityFor(
      this,
      user,
      now: now,
      hasValidInvite: hasValidInvite,
    )) {
      EventPast() => EventSignUpStatus.past,
      EventFull() => EventSignUpStatus.full,
      Eligible() => EventSignUpStatus.eligible,
      _ => EventSignUpStatus.ineligible,
    };
  }

  String get title => eventDisplayTitle(
    name: name,
    startTime: startTime,
    eventFormat: eventFormat,
  );

  String get legacyDerivedTitle =>
      eventLegacyDerivedTitle(startTime: startTime, eventFormat: eventFormat);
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
