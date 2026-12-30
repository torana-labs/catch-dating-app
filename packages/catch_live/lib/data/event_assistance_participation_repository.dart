import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callables/get_event_assistance_host_guests_callable_request.g.dart';
import 'package:catch_platform/schema_contracts/generated/callables/get_event_assistance_participation_callable_request.g.dart';
import 'package:catch_platform/schema_contracts/generated/callables/set_event_assistance_participation_callable_request.g.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:collection/collection.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_participation_repository.g.dart';

/// Reads and records guests' breaks through the server, which checks the
/// caller and the guest's current registration each time.
class EventAssistanceParticipationRepository {
  const EventAssistanceParticipationRepository(this._functions);

  final FirebaseFunctions _functions;

  static const _pageSize = 50;

  Future<EventAssistanceParticipationView> fetch(
    EventAssistanceGuestScope scope,
  ) => withBackendErrorContext(
    () async {
      final response = await _functions
          .httpsCallable('getEventAssistanceParticipation')
          .call<Object?>(
            GetEventAssistanceParticipationCallableRequest(
              context: scope.context,
              attendeeId: scope.attendeeId,
            ).toJson(),
          );
      final result = EventAssistanceParticipationResult.fromCallableData(
        response.data,
        expectedScope: scope,
      );
      if (result.outcome != EventParticipationOutcome.read) {
        throw const FormatException('Invalid participation read outcome.');
      }
      return result.view;
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'load guest participation',
      resource: 'eventAssistanceGuests',
    ),
    mapper: mapMissingCallableAsUnavailable,
  );

  /// Which of [attendeeIds] are on a break or gone, by attendee id. Guests
  /// nobody has marked, and those marked for an earlier registration, are
  /// left out. The server answers for at most [_pageSize] guests at a time.
  Future<Map<String, EventAssistanceParticipation>> fetchAway({
    required String organizerId,
    required String eventId,
    required List<String> attendeeIds,
  }) => withBackendErrorContext(
    () async {
      final callable = _functions.httpsCallable('getEventAssistanceHostGuests');
      final context = {
        'mode': 'live',
        'eventId': eventId,
        'organizerId': organizerId,
      };
      final pages = await Future.wait([
        for (final ids in attendeeIds.slices(_pageSize))
          callable
              .call<Object?>(
                GetEventAssistanceHostGuestsCallableRequest(
                  context: context,
                  attendeeIds: ids,
                ).toJson(),
              )
              .then((response) => awayGuestsFromCallableData(response.data)),
      ]);
      return {for (final page in pages) ...page};
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'load guests on a break',
      resource: 'eventAssistanceGuests',
    ),
    mapper: mapMissingCallableAsUnavailable,
  );

  Future<EventAssistanceParticipationResult> apply(
    EventAssistanceParticipationChange change,
  ) => withBackendErrorContext(
    () async {
      final response = await _functions
          .httpsCallable('setEventAssistanceParticipation')
          .call<Object?>(
            SetEventAssistanceParticipationCallableRequest(
              command: change.command,
              expectedSourceHash: change.snapshot.sourceHash,
            ).toJson(),
          );
      final result = EventAssistanceParticipationResult.fromCallableData(
        response.data,
        expectedScope: change.snapshot.scope,
      );
      result.requireChange(change);
      // A replay can return a newer current view. Keep its receipt revision
      // separate; never overwrite that view with the originally requested state.
      return result;
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'update guest participation',
      resource: 'eventAssistanceGuests',
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

@riverpod
EventAssistanceParticipationRepository eventAssistanceParticipationRepository(
  Ref ref,
) => EventAssistanceParticipationRepository(
  ref.watch(firebaseFunctionsProvider),
);
