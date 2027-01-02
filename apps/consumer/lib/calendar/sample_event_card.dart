import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_ui/catch_ui.dart';

/// An event with stand-in words on January [day], for the shape a page loads
/// in.
GuestEventCard sampleEventCard(int day) => GuestEventCard(
  eventId: '$day',
  organizerId: '',
  name: CatchSkeleton.sampleDateText,
  published: true,
  status: EventLifecycleStatus.active,
  startTime: DateTime(2030, 1, day),
  endTime: null,
  eventTimezone: null,
  eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.values.first),
  distanceKm: null,
  pace: null,
  meetingPoint: CatchSkeleton.sampleTimestampText,
  meetingLocation: null,
  startingPointLat: null,
  startingPointLng: null,
  locationDetails: null,
  description: '',
  capacityLimit: 1,
  priceInPaise: null,
  currency: null,
  priceHiddenUntilBookingOpens: true,
  publicRegistrationEnabled: true,
  demandPricing: false,
  synthetic: true,
);
