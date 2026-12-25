import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';

/// The cards the guest event triggers write for [events], in order.
List<GuestEventCard> guestEventCardsOf(Iterable<Event> events) => [
  for (final event in events) GuestEventCard.fromEvent(event),
];
