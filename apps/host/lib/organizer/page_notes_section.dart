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
    this.changing = const {},
    this.errors = const {},
  });

  /// In the page's order.
  final List<OrganizerNote> notes;
  final ValueChanged<OrganizerNote> onNote;

  /// The notes whose change is on its way.
  final Set<String> changing;

  /// Why a note's last change did not go through, by its id.
  final Map<String, Object> errors;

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
          if (errors[note.id] case final error?)
            CatchLocalizedErrorBanner(
              error,
              context: AppErrorContext.organizer,
            ),
          CatchLinkRow(
            key: ValueKey<String>('page-notes-${note.id}'),
            title: note.text,
            support: organizerNoteDetail(note, l10n),
            busy: changing.contains(note.id),
            onTap: changing.contains(note.id) ? null : () => onNote(note),
          ),
        ],
      ],
    );
  }
}
