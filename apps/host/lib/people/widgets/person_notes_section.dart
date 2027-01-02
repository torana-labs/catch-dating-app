import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The team's tags, the latest note, and the notes before it behind the last
/// row. The tags' row edits them; without any, Add a tag in the header does.
class HostPersonNotesSection extends StatefulWidget {
  const HostPersonNotesSection({
    super.key,
    required this.state,
    required this.now,
    required this.onEditTags,
    required this.onEditNote,
  });

  final HostPersonState state;
  final DateTime now;

  /// Opens the sheet that adds tags and takes them away.
  final VoidCallback? onEditTags;
  final ValueChanged<HostCustomerNote>? onEditNote;

  @override
  State<HostPersonNotesSection> createState() => _HostPersonNotesSectionState();
}

class _HostPersonNotesSectionState extends State<HostPersonNotesSection> {
  bool _older = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = widget.state.detail;
    final tags = detail?.manualTags ?? const [];
    final notes = detail?.notes ?? const <HostCustomerNote>[];
    final shown = _older ? notes : notes.take(1);
    return CatchSection(
      title: l10n.hostPeopleNotesTitle,
      action: switch (widget.onEditTags) {
        final edit? when tags.isEmpty => CatchSectionAction(
          label: l10n.hostPeopleAddTag,
          onPressed: edit,
        ),
        _ => null,
      },
      more: !_older && notes.length > 1
          ? CatchSectionMore(
              key: const ValueKey<String>('host-person-older-notes'),
              label: l10n.hostPeopleOlderNotes(count: notes.length - 1),
              onPressed: () => setState(() => _older = true),
            )
          : null,
      footer: CatchText(
        [
          if (_older && (detail?.notesTruncated ?? false))
            l10n.hostPeopleNotesLimit(count: notes.length),
          l10n.hostPeopleNotesNote,
        ].join('\n'),
        variant: CatchTextVariant.bodyMeta,
        tone: CatchTextTone.secondary,
      ),
      children: [
        if (tags.isNotEmpty)
          CatchFactRow(
            key: const ValueKey<String>('host-person-tags'),
            label: l10n.hostPeopleFilterTags,
            value: [for (final tag in tags) tag.label].join(' · '),
            action: switch (widget.onEditTags) {
              final edit? => CatchRowEndAction(
                key: const ValueKey<String>('host-person-edit-tags'),
                label: l10n.hostPeopleEditTags,
                onPressed: edit,
              ),
              null => null,
            },
          ),
        for (final (index, note) in shown.indexed)
          CatchFactRow(
            key: ValueKey<String>('host-person-note-${note.noteId}'),
            label: note.wasEdited
                ? l10n.hostPeopleNoteEdited(
                    date: peopleHistoryDate(note.updatedAt, widget.now),
                  )
                : peopleHistoryDate(note.updatedAt, widget.now),
            value: note.body,
            action: switch (widget.onEditNote) {
              final edit? => CatchRowEndAction(
                key: ValueKey<String>(
                  index == 0
                      ? 'host-person-edit-note'
                      : 'host-person-edit-note-${note.noteId}',
                ),
                label: l10n.hostPeopleEditNote,
                onPressed: () => edit(note),
              ),
              null => null,
            },
          ),
      ],
    );
  }
}
