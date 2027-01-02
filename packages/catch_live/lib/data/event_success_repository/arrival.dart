part of '../event_success_repository.dart';

mixin _EventSuccessArrivalRepository on _EventSuccessRepositoryCore {
  Stream<EventSuccessArrivalMission?> watchArrivalMissionForUser({
    required String eventId,
    required String uid,
  }) => withBackendErrorStream(
    () => _arrivalMissionDoc(
      eventId: eventId,
      uid: uid,
    ).snapshots().map((doc) => doc.exists ? doc.data() : null),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'load your First Hello mission',
      resource: _arrivalMissionsPath,
    ),
  );

  Future<void> startFirstHelloMission({
    required Event event,
    required String venueSessionToken,
  }) => _server.tellServer(
    'startEventSuccessFirstHelloMission',
    payload: StartEventSuccessFirstHelloMissionCallableRequest(
      eventId: event.id,
      venueSessionToken: venueSessionToken,
    ).toJson(),
    action: 'start First Hello mission',
    resource: _arrivalMissionsPath,
  );

  Future<void> completeFirstHelloMission({
    required Event event,
    required String answerId,
  }) => _server.tellServer(
    'completeEventSuccessFirstHelloMission',
    payload: CompleteEventSuccessFirstHelloMissionCallableRequest(
      eventId: event.id,
      answerId: answerId,
    ).toJson(),
    action: 'complete First Hello mission',
    resource: _arrivalMissionsPath,
  );
}
