import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';

/// A page record for [event], for tests and catalogs that already have it.
/// The real one is built on the server; `packages/catch_organizers/test/domain/event_page_test.dart`
/// reads the contract's own.
EventPage buildEventPage(
  Event event, {
  Organizer? organizer,
  List<Review> reviews = const [],
  List<Event> moreEvents = const [],
  bool verified = false,
  String? included,
  String? requirements,
  String? accessibility,
  List<EventPageWelcome> welcome = const [],
  bool womenLed = false,
}) {
  final listed = pageEventOf(event);
  final admission = event.effectiveEventPolicy.admissionPolicy;
  final rated = organizer?.verifiedRating;
  final meeting = event.effectiveMeetingLocation;
  return EventPage(
    eventId: event.id,
    path: listed.path,
    title: event.title,
    activityKind: event.activityKind,
    startTime: event.startTime,
    endTime: event.endTime,
    timezone: event.eventTimezone,
    summary: event.description.trim(),
    place: EventPageVenue(
      name: event.locationName,
      address: meeting?.address,
      notes: event.locationNotes,
      coordinate: LocationCoordinate.fromNullable(
        latitude: event.effectiveStartingPointLat,
        longitude: event.effectiveStartingPointLng,
      ),
    ),
    priceLabel: listed.priceLabel,
    isPaid: event.priceInPaise > 0 && !event.priceHiddenForGuests,
    photoUrl: event.photoUrl,
    plan: [
      for (final step in event.itinerary)
        EventPageStep(
          offsetMinutes: step.offsetMinutes,
          title: step.title,
          description: step.description,
          routeDistanceMeters: step.routeDistanceMeters,
        ),
    ],
    included: included,
    welcome: welcome,
    womenLed: womenLed,
    requirements: requirements,
    accessibility: accessibility,
    cancellationPolicy: event.isFree
        ? EventCancellationPolicyId.notApplicable
        : event.effectiveEventPolicy.cancellationPolicy.id,
    joining: switch (admission.format) {
      EventAdmissionFormat.manualApproval => const [EventPageJoining.approval],
      EventAdmissionFormat.inviteOnly => const [EventPageJoining.invitation],
      EventAdmissionFormat.membersOnly => const [EventPageJoining.membership],
      _ => const [],
    },
    bookedCount: event.signedUpCount,
    spotsLeft: event.spotsRemaining,
    showsWhoIsGoing: event.showGuestList,
    cancelled: event.isCancelled,
    organizer: EventPageOrganizerCard(
      organizerId: event.organizerId,
      name: organizer?.name ?? event.organizerSummary?.name ?? event.title,
      path: '/organizers/${event.organizerId}/',
      city: organizer == null ? 'Mumbai' : cityLabel(organizer.location),
      logoUrl: organizer?.logoPhotoUrl,
      verified: verified,
      followerCount: organizer?.memberCount ?? 0,
      rating: rated?.average,
      reviewCount: rated?.count ?? 0,
    ),
    reviews: [for (final review in reviews) pageReviewOf(review)],
    moreEvents: [
      for (final other in moreEvents)
        if (other.id != event.id && !other.isCancelled) pageEventOf(other),
    ],
  );
}
