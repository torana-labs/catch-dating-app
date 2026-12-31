import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'create_event_draft_controller.g.dart';

/// **Pattern A: Action controller + static Mutations**
///
/// Owns create-event draft persistence. The create-event screen still owns form
/// field controllers and draft restoration because those are UI mechanics.
@riverpod
class CreateEventDraftController extends _$CreateEventDraftController {
  @override
  void build() {}

  Future<EventDraft?> saveDraft(EventDraft draft) async {
    if (draft.isEmpty) return null;

    final uid = requireSignedInUid(ref, action: 'save draft');
    await ref
        .read(eventDraftRepositoryProvider)
        .saveDraft(userId: uid, draft: draft);
    return draft;
  }

  /// The phone's copy of the draft that became [eventId], with what the host
  /// typed and never sent; null when this phone has none.
  Future<EventDraft?> draftOfEvent({
    required String organizerId,
    required String eventId,
  }) async {
    final uid = requireSignedInUid(ref, action: 'load drafts');
    final drafts = await ref
        .read(eventDraftRepositoryProvider)
        .loadDrafts(organizerId: organizerId, userId: uid);
    return drafts
        .where((draft) => draft.eventCreateReceiptEventId == eventId)
        .firstOrNull;
  }

  Future<void> deleteDraft({
    required String organizerId,
    required String draftId,
  }) {
    final uid = requireSignedInUid(ref, action: 'delete draft');
    return ref
        .read(eventDraftRepositoryProvider)
        .deleteDraft(organizerId: organizerId, userId: uid, draftId: draftId);
  }

  Future<PrivateEventCreateReceipt> createPrivateEvent({
    required String organizerId,
    required String requestId,
    required PrivateEventBasics basics,
  }) => ref
      .read(privateEventSetupTimelineRepositoryProvider)
      .create(organizerId: organizerId, requestId: requestId, basics: basics);

  Future<PrivateEventCreateReceipt> updatePrivateEventBasics(
    PrivateEventBasicsUpdateRequest request,
  ) => ref.read(privateEventSetupTimelineRepositoryProvider).update(request);
}
