import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_pages/organizer/widgets/organizer_notes_section.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The notes on your page, a row each, and under them what they are for.
class OrganizerPageNotesSection extends StatelessWidget {
  const OrganizerPageNotesSection({
    super.key,
    required this.notes,
    required this.onNote,
    this.changed,
    this.changing = false,
    this.error,
  });

  /// In the page's order.
  final List<OrganizerNote> notes;
  final ValueChanged<OrganizerNote> onNote;

  /// The note whose change is on its way, or went wrong.
  final String? changed;
  final bool changing;

  /// Why the last change did not go through.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final help = CatchText(
      l10n.hostOrganizerPageNotesHelp(count: organizerNoteLimit),
      variant: CatchTextVariant.bodySmall,
      tone: CatchTextTone.secondary,
    );
    if (notes.isEmpty) return help;
    return CatchSection(
      footer: help,
      children: [
        for (final note in notes) ...[
          if (error case final error? when note.id == changed)
            CatchLocalizedErrorBanner(
              error,
              context: AppErrorContext.organizer,
            ),
          CatchLinkRow(
            key: ValueKey<String>('page-notes-${note.id}'),
            title: note.text,
            support: organizerNoteDetail(note, l10n),
            busy: changing && note.id == changed,
            onTap: () => onNote(note),
          ),
        ],
      ],
    );
  }
}
