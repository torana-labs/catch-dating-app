import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_organizers/data/organizer_draft_repository.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'create_organizer_draft_controller.g.dart';

/// **Pattern A: Action controller + static Mutations**
///
/// Owns local create-club draft persistence. The screen owns text
/// controllers and restoration because those are UI mechanics.
@riverpod
class CreateOrganizerDraftController extends _$CreateOrganizerDraftController {
  static final loadDraftMutation = Mutation<OrganizerDraft?>();
  static final saveDraftMutation = Mutation<OrganizerDraft?>();
  static final deleteDraftMutation = Mutation<void>();

  /// Saving and deleting take turns, so a late save never brings back a draft
  /// that is done with.
  final _writes = WritesInTurn<OrganizerDraft?>();

  @override
  void build() {}

  Future<OrganizerDraft?> loadDraft() {
    final uid = requireSignedInUid(ref, action: 'load organizer draft');
    return ref.read(organizerDraftRepositoryProvider).loadDraft(userId: uid);
  }

  Future<OrganizerDraft?> saveDraft(OrganizerDraft draft) =>
      _writes.run(() => _saveDraft(draft), action: draft);

  Future<OrganizerDraft?> _saveDraft(OrganizerDraft draft) async {
    if (draft.isEmpty) return null;

    final uid = requireSignedInUid(ref, action: 'save organizer draft');
    await ref
        .read(organizerDraftRepositoryProvider)
        .saveDraft(userId: uid, draft: draft);
    return draft;
  }

  Future<void> deleteDraft() {
    final uid = requireSignedInUid(ref, action: 'delete organizer draft');
    final drafts = ref.read(organizerDraftRepositoryProvider);
    return _writes.run(() async {
      await drafts.deleteDraft(userId: uid);
      return null;
    }, action: (uid,));
  }
}
