import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'organizer_note.freezed.dart';
part 'organizer_note.g.dart';

/// A short line the organizer's team put on their page.
@freezed
abstract class OrganizerNote with _$OrganizerNote {
  const factory OrganizerNote({
    required String id,
    required String text,

    /// Shown first; a page has at most one.
    required bool pinned,
    @TimestampConverter() required DateTime createdAt,
  }) = _OrganizerNote;

  factory OrganizerNote.fromJson(Map<String, dynamic> json) =>
      _$OrganizerNoteFromJson(json);
}

/// The most notes a page holds.
const int organizerNoteLimit = 5;

/// [notes] as the page shows them: the pinned one, then the newest.
List<OrganizerNote> organizerNotesInOrder(List<OrganizerNote> notes) =>
    [...notes]..sort(
      (a, b) => a.pinned != b.pinned
          ? (a.pinned ? -1 : 1)
          : b.createdAt.compareTo(a.createdAt),
    );
