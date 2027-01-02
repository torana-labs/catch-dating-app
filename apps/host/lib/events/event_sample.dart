import 'package:catch_events/domain/event.dart';
import 'package:catch_ui/catch_ui.dart';

/// An event of the usual shape that starts at [start]: what a page draws grey
/// while the real one loads.
Event sampleHostEvent(DateTime start) => Event(
  id: 'loading-${start.millisecondsSinceEpoch}',
  organizerId: 'loading',
  name: CatchSkeleton.sampleRecordTitle,
  startTime: start,
  endTime: start.add(const Duration(hours: 2)),
  meetingPoint: CatchSkeleton.sampleLocationText,
  distanceKm: 0,
  pace: PaceLevel.easy,
  capacityLimit: 24,
  bookedCount: 12,
  setupRevision: 1,
  description: '',
  priceInPaise: 0,
);
