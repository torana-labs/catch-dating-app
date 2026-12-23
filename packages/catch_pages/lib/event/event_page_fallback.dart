import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_price_copy.dart';

/// The page for [event] while it has no page record: one published a moment
/// ago, or one whose record is withheld. A guest with a place must still find
/// it, check in and cancel. What only the record knows (reviews, other events,
/// what is included) is left out.
EventPage eventPageWithoutRecord(
  Event event,
  Organizer organizer,
  AppLocalizations l10n,
) {
  final meeting = event.effectiveMeetingLocation;
  final rated = organizer.verifiedRating;
  return EventPage(
    eventId: event.id,
    path: '/events/${Uri.encodeComponent(event.id)}/',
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
    priceLabel: eventPriceLabel(l10n, event),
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
    cancellationPolicy: event.isFree
        ? EventCancellationPolicyId.notApplicable
        : event.effectiveEventPolicy.cancellationPolicy.id,
    joining: switch (event.effectiveEventPolicy.admissionPolicy.format) {
      EventAdmissionFormat.manualApproval => const [EventPageJoining.approval],
      EventAdmissionFormat.inviteOnly => const [EventPageJoining.invitation],
      EventAdmissionFormat.membersOnly => const [EventPageJoining.membership],
      _ => const [],
    },
    bookedCount: event.signedUpCount,
    spotsLeft: event.externalBooking == null ? event.spotsRemaining : null,
    showsWhoIsGoing: event.showGuestList,
    cancelled: event.isCancelled,
    organizer: EventPageOrganizerCard(
      organizerId: organizer.id,
      name: organizer.name,
      path: '/organizers/${Uri.encodeComponent(organizer.id)}/',
      city: cityLabel(organizer.location),
      logoUrl: organizer.logoPhotoUrl,
      followerCount: organizer.followerCount,
      rating: rated?.average,
      reviewCount: rated?.count ?? 0,
    ),
  );
}
