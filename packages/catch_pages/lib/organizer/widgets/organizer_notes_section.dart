import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Short lines from the team, a tile each: what it says, then when it went up
/// and whether it is the pinned one.
class OrganizerNotesSection extends StatelessWidget {
  const OrganizerNotesSection({super.key, required this.notes});

  final List<OrganizerNote> notes;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.organizerPageNotes,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            for (final note in notes)
              CatchSurface(
                key: ValueKey<String>('organizer-note-${note.id}'),
                child: CatchStack(
                  gap: CatchStackGap.g4,
                  children: [
                    CatchText(note.text, variant: CatchTextVariant.body),
                    CatchText(
                      organizerNoteDetail(note, l10n),
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// "Pinned · 24 Oct", or the date alone.
String organizerNoteDetail(OrganizerNote note, AppLocalizations l10n) => [
  if (note.pinned) l10n.organizerPageNotePinned,
  EventFormatters.shortDate(note.createdAt.toLocal()),
].join(' · ');
