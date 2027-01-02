part of '../event_success_repository.dart';

mixin _EventSuccessAccountabilityRepository on _EventSuccessRepositoryCore {
  Future<void> setAccountabilityResolution({
    required String eventId,
    required String attendeeId,
    required EventSuccessAccountabilityResolution? resolution,
  }) => _server.tellServer(
    'setEventSuccessAccountabilityResolution',
    payload: SetEventSuccessAccountabilityResolutionCallableRequest(
      eventId: eventId,
      attendeeId: attendeeId,
      resolution: resolution?.name ?? 'unresolved',
    ).toJson(),
    action: 'resolve event accountability sweep',
    resource: 'eventAttendees',
  );
}
