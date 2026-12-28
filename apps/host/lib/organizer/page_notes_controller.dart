import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'page_notes_controller.g.dart';

/// The notes on the organizer's page. What changed comes back with the
/// organizer, so this holds nothing.
@riverpod
class OrganizerPageNotesController extends _$OrganizerPageNotesController {
  static final addMutation = Mutation<void>();
  static final changeMutation = Mutation<void>();

  @override
  void build() {}

  /// Puts [text] on the page. Pass the same [requestId] to try again.
  Future<void> add({
    required String organizerId,
    required String requestId,
    required String text,
    required bool pinned,
  }) => ref
      .read(organizerPageRepositoryProvider)
      .addNote(
        organizerId: organizerId,
        requestId: requestId,
        text: text.trim(),
        pinned: pinned,
      );

  Future<void> pin({
    required String organizerId,
    required String noteId,
    required bool pinned,
  }) => ref
      .read(organizerPageRepositoryProvider)
      .pinNote(
        organizerId: organizerId,
        requestId: hostEventRequestId(),
        noteId: noteId,
        pinned: pinned,
      );

  Future<void> remove({required String organizerId, required String noteId}) =>
      ref
          .read(organizerPageRepositoryProvider)
          .removeNote(
            organizerId: organizerId,
            requestId: hostEventRequestId(),
            noteId: noteId,
          );
}
