import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show ManageEventEntryCallableRequest;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_entry_repository.g.dart';

/// A booked guest's pair or team. The server decides every change.
class EventEntryRepository {
  const EventEntryRepository(this._functions);

  final FirebaseFunctions _functions;

  /// Where the caller stands, and what the link to [entryId] points to.
  Future<EventEntryView> view(String eventId, {String? entryId}) =>
      _manage(eventId, 'view', entryId: entryId);

  /// Starts a pair or team; without a [name] it gets a number.
  Future<EventEntryView> start(String eventId, {String? name}) =>
      _manage(eventId, 'start', name: name);

  Future<EventEntryView> join(String eventId, String entryId) =>
      _manage(eventId, 'join', entryId: entryId);

  Future<EventEntryView> leave(String eventId) => _manage(eventId, 'leave');

  Future<EventEntryView> _manage(
    String eventId,
    String action, {
    String? entryId,
    String? name,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('manageEventEntry')
          .call<Object?>(
            ManageEventEntryCallableRequest(
              eventId: eventId,
              action: action,
              entryId: entryId,
              name: name,
            ).toJson(),
          );
      return EventEntryView.fromCallableData(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: '$action event entry',
      resource: 'eventEntries',
    ),
  );
}

// keepalive: account-free: One Firebase-backed repository instance serves every
// event.
@Riverpod(keepAlive: true)
EventEntryRepository eventEntryRepository(Ref ref) =>
    EventEntryRepository(ref.watch(firebaseFunctionsProvider));
