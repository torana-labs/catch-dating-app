import 'package:catch_events/events.dart';

const swipeWindowDuration = Duration(hours: 24);
const swipeWindowClockTick = Duration(seconds: 30);

DateTime swipeWindowClosesAt(Event event) =>
    event.endTime.add(swipeWindowDuration);

bool hasOpenSwipeWindow(Event event, {required DateTime now}) {
  if (event.endTime.isAfter(now)) return false;
  return !swipeWindowClosesAt(event).isBefore(now);
}

/// When a guest event card's Catch window closes, or null for a card with no
/// valid end.
DateTime? cardSwipeWindowClosesAt(GuestEventCard card) =>
    card.endTime?.add(swipeWindowDuration);

/// Whether a guest event card's Catch window is open at [now].
bool hasOpenCardSwipeWindow(GuestEventCard card, {required DateTime now}) {
  final end = card.endTime;
  final closesAt = cardSwipeWindowClosesAt(card);
  if (end == null || closesAt == null || end.isAfter(now)) return false;
  return !closesAt.isBefore(now);
}
