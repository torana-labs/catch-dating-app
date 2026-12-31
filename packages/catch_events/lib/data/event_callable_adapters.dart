import 'package:catch_events/data/generated/create_event_callable_request.g.dart'
    show CreateEventPrivateAccess;
import 'package:catch_events/domain/event.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show UpdateEventCallableRequest;

UpdateEventCallableRequest updateEventCallableRequestFromEvent(
  Event event, {
  bool includePolicy = false,
  String? inviteCode,
  bool includeWomenLed = false,
}) {
  final effectiveMeetingLocation = event.effectiveMeetingLocation;
  if (effectiveMeetingLocation == null) {
    throw StateError(
      'Cannot update an event without exact meeting coordinates.',
    );
  }
  final meetingLocation = effectiveMeetingLocation.normalized();
  final fields = <String, Object?>{
    'name': event.name.trim(),
    'startTimeMillis': event.startTime.millisecondsSinceEpoch,
    'endTimeMillis': event.endTime.millisecondsSinceEpoch,
    'meetingPoint': meetingLocation.name,
    'meetingLocation': meetingLocation.toJson(),
    'startingPointLat': meetingLocation.latitude,
    'startingPointLng': meetingLocation.longitude,
    'locationDetails': meetingLocation.notes,
    'itinerary': event.itinerary.map((entry) => entry.toJson()).toList(),
    'photoUrl': event.photoUrl,
    // An event with a cover and no photo list keeps its cover; otherwise an
    // empty list takes the last photo off.
    if (event.eventPhotos.isNotEmpty || event.photoUrl == null)
      'eventPhotos': [
        for (final photo in event.eventPhotos)
          firestoreCallableJsonValue(photo.toJson()),
      ],
    'distanceKm': event.distanceKm,
    'pace': event.pace.name,
    'description': event.description,
    'eventFormat': event.eventFormat.toJson(),
    // Sent only when it changed: an override an admin has since locked would
    // refuse the whole edit. Null follows the organizer again.
    if (includeWomenLed) 'womenLed': event.womenLed?.value,
  };
  if (includePolicy) {
    fields.addAll({
      'capacityLimit': event.capacityLimit,
      'priceInPaise': event.priceInPaise,
      'constraints': event.constraints.toJson(),
      'eventPolicy': event.eventPolicy?.toJson(),
      'privateAccess': ?_privateAccessJson(inviteCode),
    });
  }
  return UpdateEventCallableRequest(
    eventId: event.id,
    fields: fields,
    expectedSetupRevision: event.setupRevision,
  );
}

CreateEventPrivateAccess? _privateAccessJson(String? inviteCode) {
  final normalized = inviteCode?.trim();
  if (normalized == null || normalized.isEmpty) return null;
  return CreateEventPrivateAccess(inviteCode: normalized);
}
