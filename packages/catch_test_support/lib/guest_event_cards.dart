import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';

/// The card the guest event triggers write for [event]: its list fields,
/// without live booking counts.
GuestEventCard guestEventCardOf(Event event) => GuestEventCard(
  eventId: event.id,
  organizerId: event.organizerId,
  name: event.name,
  published: true,
  status: event.status,
  startTime: event.startTime,
  endTime: event.endTime,
  eventTimezone: event.eventTimezone,
  eventFormat: event.eventFormat,
  distanceKm: event.distanceKm,
  pace: event.pace,
  meetingPoint: event.meetingPoint,
  meetingLocation: event.meetingLocation,
  startingPointLat: event.startingPointLat,
  startingPointLng: event.startingPointLng,
  locationDetails: event.locationDetails,
  description: event.description,
  capacityLimit: event.capacityLimit,
  priceInPaise: event.priceInPaise,
  currency: event.currency,
  priceHiddenUntilBookingOpens: event.priceHiddenUntilBookingOpens,
  publicRegistrationEnabled: event.publicRegistrationEnabled,
  demandPricing: event.effectiveEventPolicy.usesDemandPricing,
  synthetic: event.synthetic,
);

/// The cards the guest event triggers write for [events], in order.
List<GuestEventCard> guestEventCardsOf(Iterable<Event> events) => [
  for (final event in events) guestEventCardOf(event),
];
