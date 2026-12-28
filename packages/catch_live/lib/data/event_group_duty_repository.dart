import 'package:catch_account/account.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_live/domain/live_tags.dart';
import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/cache/callable_read.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callables/get_event_group_duties_callable_request.g.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_group_duty_repository.g.dart';

/// Reads the signed-in staff member's own groups. The group documents are
/// closed to staff, so the server answers with their groups and nothing else.
class EventGroupDutyRepository {
  const EventGroupDutyRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<EventGroupDuties> read(EventGroupDutyRead read) =>
      withBackendErrorContext(
        () async {
          final response = await _functions
              .httpsCallable('getEventGroupDuties')
              .call<Object?>(
                GetEventGroupDutiesCallableRequest(
                  context: {
                    'mode': 'live',
                    'organizerId': read.organizerId,
                    'eventId': read.eventId,
                  },
                ).toJson(),
              );
          return EventGroupDuties.fromCallableData(
            response.data,
            organizerId: read.organizerId,
            eventId: read.eventId,
            actorUid: read.session.uid,
          );
        },
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'load your groups',
          resource: 'eventStaffGrants',
        ),
        mapper: mapMissingCallableAsUnavailable,
      );
}

@riverpod
EventGroupDutyRepository eventGroupDutyRepository(Ref ref) =>
    EventGroupDutyRepository(ref.watch(firebaseFunctionsProvider));

/// One staff member's groups at one event, in one signed-in period.
final class EventGroupDutyRead implements CacheQuery<EventGroupDutyRead> {
  const EventGroupDutyRead({
    required this.session,
    required this.organizerId,
    required this.eventId,
  });

  final AuthenticatedSession session;
  final String organizerId, eventId;

  @override
  EventGroupDutyRead toRequest() => this;

  @override
  bool operator ==(Object other) =>
      other is EventGroupDutyRead &&
      identical(other.session, session) &&
      other.organizerId == organizerId &&
      other.eventId == eventId;

  @override
  int get hashCode =>
      Object.hash(identityHashCode(session), organizerId, eventId);
}

/// The staff member's groups, read again on every return and after each of
/// their own records ([LiveTags.groupDuties]); there is no polling.
///
/// Another provider must listen to it, never watch it: see the freshness
/// table in docs/screen_data_caching.md.
@riverpod
class EventGroupDutyBoard extends _$EventGroupDutyBoard {
  @override
  Future<CachedRead<EventGroupDuties>> build(EventGroupDutyRead read) async {
    ref.watch(authenticatedSessionProvider);
    _requireSession(read.session);
    ref.providesTags({LiveTags.groupDuties(read.eventId)});
    final duties = await ref.callableRead(
      policy: CachePolicies.liveOperations,
      query: read,
      fetch: ref.watch(eventGroupDutyRepositoryProvider).read,
      refreshing: state.hasValue,
    );
    _requireSession(read.session);
    return duties;
  }

  void _requireSession(AuthenticatedSession session) {
    if (!ref.mounted ||
        !identical(ref.read(authenticatedSessionProvider).value, session)) {
      throw const SignInRequiredException('load your groups');
    }
  }
}
