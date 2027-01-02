part of '../event_success_repository.dart';

mixin _EventSuccessPresenceRepository on _EventSuccessRepositoryCore {
  Future<EventSuccessPresenceHeartbeat> heartbeatPresence({
    required String eventId,
  }) => _server.callServer(
    'heartbeatEventSuccessPresence',
    payload: HeartbeatEventSuccessPresenceCallableRequest(
      eventId: eventId,
      surface: 'flutter',
    ).toJson(),
    action: 'keep event presence active',
    resource: 'eventSuccessPresence',
    parse: (data) => EventSuccessPresenceHeartbeat.fromJson(
      Map<String, dynamic>.from(data as Map),
    ),
  );

  Future<EventSuccessLateArrivalResolution> resolveLateArrival({
    required String eventId,
    required String uid,
    required int expectedRevision,
  }) => _server.callServer(
    'resolveEventSuccessLateArrival',
    payload: ResolveEventSuccessLateArrivalCallableRequest(
      eventId: eventId,
      uid: uid,
      expectedRevision: expectedRevision,
      confirmed: true,
    ).toJson(),
    action: 'place a late event attendee',
    resource: _lateArrivalsPath,
    parse: (data) => EventSuccessLateArrivalResolution.fromJson(
      Map<String, dynamic>.from(data as Map),
    ),
  );

  Stream<EventSuccessLateArrivalResolution?> watchLateArrivalResolution({
    required String eventId,
    required String uid,
  }) => withBackendErrorStream(
    () => _db
        .collection(_lateArrivalsPath)
        .doc('${eventId}_$uid')
        .snapshots()
        .map((doc) {
          final data = doc.data();
          return data == null
              ? null
              : EventSuccessLateArrivalResolution.fromJson(data);
        }),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'load your late-arrival placement',
      resource: _lateArrivalsPath,
    ),
  );
}
