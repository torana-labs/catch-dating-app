import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_ui/catch_ui.dart';

/// The guest's saves, split the way Saved shows them: the next one to come,
/// the rest still to come, and the ones that have gone by.
class SavedEventsListState {
  const SavedEventsListState({
    required this.upcoming,
    required this.past,
    required this.now,
  });

  factory SavedEventsListState.from(
    List<GuestEventCard> events, {
    required DateTime now,
  }) {
    final upcoming = <GuestEventCard>[];
    final past = <GuestEventCard>[];
    for (final event in events) {
      if (event.startTime.isBefore(now)) {
        past.add(event);
      } else {
        upcoming.add(event);
      }
    }

    upcoming.sort((a, b) => a.startTime.compareTo(b.startTime));
    past.sort((a, b) => b.startTime.compareTo(a.startTime));

    return SavedEventsListState(
      upcoming: List.unmodifiable(upcoming),
      past: List.unmodifiable(past),
      now: now,
    );
  }

  /// A next save and two later ones, whose shape the page loads in.
  static final sample = SavedEventsListState.from([
    for (var day = 1; day <= 3; day += 1)
      GuestEventCard(
        eventId: '$day',
        organizerId: '',
        name: CatchSkeleton.sampleDateText,
        published: true,
        status: EventLifecycleStatus.active,
        startTime: DateTime(2030, 1, day),
        endTime: null,
        eventTimezone: null,
        eventFormat: EventFormatSnapshot.fromActivityKind(
          ActivityKind.values.first,
        ),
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
      ),
  ], now: DateTime(2029));

  /// Saves still to come, soonest first.
  final List<GuestEventCard> upcoming;

  /// Saves that have started or gone by, latest first.
  final List<GuestEventCard> past;
  final DateTime now;

  bool get isEmpty => upcoming.isEmpty && past.isEmpty;

  /// The soonest save still to come, shown first and large.
  GuestEventCard? get next => upcoming.isEmpty ? null : upcoming.first;

  /// Every save still to come after [next].
  List<GuestEventCard> get later => upcoming.skip(1).toList();

  /// Every save, upcoming then past.
  List<GuestEventCard> get orderedEvents => [...upcoming, ...past];

  Iterable<String> get organizerIds =>
      orderedEvents.map((event) => event.organizerId);
}
