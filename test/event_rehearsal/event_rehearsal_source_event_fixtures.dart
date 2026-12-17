import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';

Event rehearsalSourceEvent() => Event(
  id: 'event-1',
  organizerId: 'club-1',
  name: 'Saturday singles mixer',
  startTime: DateTime(2026, 9, 5, 19),
  endTime: DateTime(2026, 9, 5, 20, 30),
  meetingPoint: 'The Courtyard',
  eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.singlesMixer),
  distanceKm: 0,
  pace: PaceLevel.easy,
  capacityLimit: 30,
  bookedCount: 24,
  description: '',
  priceInPaise: 0,
);
