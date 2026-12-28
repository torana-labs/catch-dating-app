import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_live/domain/event_assistance_parsing.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/schema_contracts/generated/callables/get_event_assistance_group_staff_callable_request.g.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_group_staff_repository.g.dart';

/// Who looks after which group: a manager listener on the event's staff
/// grants. Assigning and removing stay commands, each checked against the
/// person's current grant.
class EventAssistanceGroupStaffRepository {
  const EventAssistanceGroupStaffRepository(this._functions, this._firestore);

  final FirebaseFunctions _functions;
  final FirebaseFirestore _firestore;

  Stream<List<EventGroupStaffDuty>> watch({
    required String organizerId,
    required String eventId,
  }) => withBackendErrorStream(
    () => _firestore
        .collection('eventStaffGrants')
        .where('eventId', isEqualTo: eventId)
        .where('organizerId', isEqualTo: organizerId)
        .orderBy('updatedAt', descending: true)
        .limit(ReadLimitPolicy.historyPage)
        .snapshots()
        .map(
          (snapshot) => [
            for (final grant in snapshot.docs)
              ...EventGroupStaffDuty.fromGrant(grant.data()),
          ],
        ),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'watch group staff',
      resource: 'eventStaffGrants',
    ),
  );

  /// Reads the person's current grant for [scope]'s group, then saves
  /// [decision] against it, so a change made elsewhere is refused instead of
  /// overwritten.
  Future<void> save({
    required EventAssistanceGroupScope scope,
    required EventGroupStaffPerson person,
    required AssistanceGroupStaffDecision decision,
    required String requestId,
  }) => withBackendErrorContext(
    () async {
      final phoneNumber = switch (person) {
        EventGroupStaffByPhone(:final phoneNumber) => phoneNumber,
        EventGroupStaffKnown() => null,
      };
      final read = await _functions
          .httpsCallable('getEventAssistanceGroupStaff')
          .call<Object?>(
            GetEventAssistanceGroupStaffCallableRequest(
              context: scope.context,
              groupId: scope.groupId,
              phoneNumber: phoneNumber,
              uid: switch (person) {
                EventGroupStaffByPhone() => null,
                EventGroupStaffKnown(:final uid) => uid,
              },
            ).toJson(),
          );
      final view = assistanceObject(assistanceObject(read.data)['view']);
      scope.requireMatch(view['context'], view['groupId']);
      await _functions
          .httpsCallable('setEventAssistanceGroupStaff')
          .call<Object?>({
            'context': scope.context,
            'groupId': scope.groupId,
            'phoneNumber': phoneNumber,
            'expectedUid': assistanceText(view['uid'], 180),
            'expectedRevision': assistanceInteger(view['revision']),
            'expectedSourceHash': assistanceHash(view['sourceHash']),
            'requestId': requestId,
            'decision': switch (decision) {
              AssistanceAssignGroupDuty(:final duty, :final expiresAt) => {
                'kind': 'assign',
                'duty': duty.name,
                'expiresAtMillis': expiresAt,
              },
              AssistanceRemoveGroupDuty() => {'kind': 'remove'},
            },
          });
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'save group staff',
      resource: 'eventStaffGrants',
    ),
    mapper: mapMissingCallableAsUnavailable,
  );
}

@riverpod
EventAssistanceGroupStaffRepository eventAssistanceGroupStaffRepository(
  Ref ref,
) => EventAssistanceGroupStaffRepository(
  ref.watch(firebaseFunctionsProvider),
  ref.watch(firebaseFirestoreProvider),
);

/// The event's group staff as its managers read them.
@riverpod
Stream<List<EventGroupStaffDuty>> eventGroupStaff(
  Ref ref, {
  required String organizerId,
  required String eventId,
}) => ref
    .watch(eventAssistanceGroupStaffRepositoryProvider)
    .watch(organizerId: organizerId, eventId: eventId);
