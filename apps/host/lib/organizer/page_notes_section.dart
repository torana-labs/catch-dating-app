import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_pages/organizer/widgets/organizer_notes_section.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The notes on your page, a row each, under what they are for, and the button
/// for a new one.
class OrganizerPageNotesSection extends StatelessWidget {
  const OrganizerPageNotesSection({
    super.key,
    required this.notes,
    required this.onAdd,
    required this.onNote,
    this.busy = false,
    this.changing,
    this.failure,
  });

  /// In the page's order.
  final List<OrganizerNote> notes;
  final VoidCallback onAdd;
  final ValueChanged<OrganizerNote> onNote;

  /// A note is on its way to the page or off it.
  final bool busy;

  /// That note, by its id.
  final String? changing;

  /// Why the last change to a note did not go through.
  final Object? failure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g16,
      align: CatchStackAlign.start,
      children: [
        CatchText(
          l10n.hostOrganizerPageNotesHelp(count: organizerNoteLimit),
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        if (failure case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.organizer),
        if (notes.isNotEmpty)
          CatchSection(
            children: [
              for (final note in notes)
                CatchLinkRow(
                  key: ValueKey<String>('page-notes-${note.id}'),
                  title: note.text,
                  support: organizerNoteDetail(note, l10n),
                  busy: note.id == changing,
                  onTap: () {
                    if (!busy) onNote(note);
                  },
                ),
            ],
          ),
        CatchButton(
          key: const ValueKey<String>('page-notes-add'),
          label: l10n.hostOrganizerPageNoteAdd,
          variant: CatchButtonVariant.secondary,
          size: CatchButtonSize.sm,
          onPressed: notes.length >= organizerNoteLimit
              ? null
              : () {
                  if (!busy) onAdd();
                },
        ),
      ],
    );
  }
}
