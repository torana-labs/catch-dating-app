import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The team's tags as chips with Add a tag, the latest note in a tile, and
/// the notes before it behind one button.
class HostPersonNotesSection extends StatefulWidget {
  const HostPersonNotesSection({
    super.key,
    required this.state,
    required this.pane,
    required this.onAddTag,
    required this.onEditNote,
  });

  final HostPersonState state;
  final bool pane;
  final VoidCallback onAddTag;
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
      note: widget.pane ? null : l10n.hostPeopleNotesNote,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g6,
          wrap: true,
          children: [
            for (final tag in tags)
              CatchChip.tag(
                key: ValueKey<String>('host-person-tag-${tag.tagId}'),
                label: tag.label,
                size: CatchChipSize.sm,
              ),
            CatchChip.filter(
              key: const ValueKey<String>('host-person-add-tag'),
              label: l10n.hostPeopleAddTag,
              size: CatchChipSize.sm,
              leading: CatchIcon(CatchIcons.add, size: CatchIconSize.xs),
              onPressed: widget.onAddTag,
            ),
          ],
        ),
        for (final (index, note) in shown.indexed)
          HostPersonNoteTile(
            note: note,
            newest: index == 0,
            onEdit: widget.onEditNote,
          ),
        if (!_older && notes.length > 1)
          CatchStack(
            direction: CatchStackDirection.row,
            children: [
              CatchButton(
                key: const ValueKey<String>('host-person-older-notes'),
                label: l10n.hostPeopleOlderNotes(count: notes.length - 1),
                variant: CatchButtonVariant.secondary,
                size: CatchButtonSize.sm,
                onPressed: () => setState(() => _older = true),
              ),
            ],
          ),
        if (_older && (detail?.notesTruncated ?? false))
          CatchText(
            l10n.hostPeopleNotesLimit(count: notes.length),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (widget.pane)
          CatchText(
            l10n.hostPeopleNotesNote,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}

/// One of the team's notes, with its date and Edit note.
class HostPersonNoteTile extends StatelessWidget {
  const HostPersonNoteTile({
    super.key,
    required this.note,
    required this.newest,
    required this.onEdit,
  });

  final HostCustomerNote note;
  final bool newest;
  final ValueChanged<HostCustomerNote>? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edit = onEdit;
    return CatchSurface(
      key: ValueKey<String>('host-person-note-${note.noteId}'),
      child: CatchStack(
        gap: CatchStackGap.g4,
        align: CatchStackAlign.start,
        children: [
          CatchText(note.body),
          CatchText(
            note.wasEdited
                ? l10n.hostPeopleNoteEdited(
                    date: AppTimeFormatters.weekdayDayMonth(note.updatedAt),
                  )
                : AppTimeFormatters.weekdayDayMonth(note.updatedAt),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
          if (edit != null)
            CatchButton(
              key: ValueKey<String>(
                newest
                    ? 'host-person-edit-note'
                    : 'host-person-edit-note-${note.noteId}',
              ),
              label: l10n.hostPeopleEditNote,
              variant: CatchButtonVariant.secondary,
              size: CatchButtonSize.sm,
              onPressed: () => edit(note),
            ),
        ],
      ),
    );
  }
}
