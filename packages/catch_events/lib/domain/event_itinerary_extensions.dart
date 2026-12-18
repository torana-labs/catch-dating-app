import 'package:catch_events/domain/event_itinerary.dart';

extension EventItineraryItemX on EventItineraryItem {
  DateTime startsAt(DateTime eventStart) =>
      eventStart.add(Duration(minutes: offsetMinutes));
}
