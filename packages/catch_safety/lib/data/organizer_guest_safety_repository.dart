import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/server_call.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        ListOrganizerGuestBlocksCallableRequest,
        ManageOrganizerGuestBlockCallableRequest,
        ReportGuestCallableRequest;
import 'package:catch_safety/domain/organizer_guest_block.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_safety/domain/safety_tags.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:catch_safety/domain/organizer_guest_block.dart';

part 'organizer_guest_safety_repository.g.dart';

/// Safety commands an organiser runs about a guest: report them to Catch,
/// stop them booking the organiser events, and list who is stopped.
///
/// Every call is a server-checked callable. The block list is not readable
/// by clients, so [listGuestBlocks] is a bounded server read (at most 500,
/// newest first) that adds each guest display name.
class OrganizerGuestSafetyRepository {
  const OrganizerGuestSafetyRepository(this._functions);

  final FirebaseFunctions _functions;

  Future<void> reportGuest({
    required String organizerId,
    required String? eventId,
    required String targetUserId,
    required PersonReportReason reason,
    String? notes,
  }) => _functions.tellServer(
    'reportGuest',
    payload: ReportGuestCallableRequest(
      organizerId: organizerId,
      eventId: eventId,
      targetUserId: targetUserId,
      reasonCode: reason.code,
      notes: notes,
    ).toJson(),
    action: 'report guest',
    resource: 'reports',
  );

  Future<List<OrganizerGuestBlock>> listGuestBlocks(String organizerId) =>
      _functions.callServer(
        'listOrganizerGuestBlocks',
        payload: ListOrganizerGuestBlocksCallableRequest(
          organizerId: organizerId,
        ).toJson(),
        action: 'list blocked guests',
        resource: 'organizerGuestBlocks',
        parse: (data) {
          final items = data is Map ? data['items'] : null;
          if (items is! List) return const <OrganizerGuestBlock>[];
          return List.unmodifiable(
            items.map(OrganizerGuestBlock.fromCallable).nonNulls,
          );
        },
      );

  Future<void> setGuestBlocked({
    required String organizerId,
    required String uid,
    required bool blocked,
  }) => _functions.tellServer(
    'manageOrganizerGuestBlock',
    payload: ManageOrganizerGuestBlockCallableRequest(
      organizerId: organizerId,
      uid: uid,
      blocked: blocked,
    ).toJson(),
    action: blocked ? 'block guest' : 'unblock guest',
    resource: 'organizerGuestBlocks',
  );
}

@riverpod
OrganizerGuestSafetyRepository organizerGuestSafetyRepository(Ref ref) =>
    OrganizerGuestSafetyRepository(ref.watch(firebaseFunctionsProvider));

/// Who the organiser has stopped booking their events, newest first.
@riverpod
Future<List<OrganizerGuestBlock>> organizerGuestBlocks(
  Ref ref,
  String organizerId,
) {
  ref.providesTags({SafetyTags.guestBlocks(organizerId)});
  return ref
      .watch(organizerGuestSafetyRepositoryProvider)
      .listGuestBlocks(organizerId);
}
