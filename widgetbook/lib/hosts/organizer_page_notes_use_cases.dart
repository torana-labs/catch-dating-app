import 'package:catch_host_app/organizer/page_note_screen.dart';
import 'package:catch_host_app/organizer/page_notes_screen.dart';
import 'package:catch_host_app/organizer/page_notes_section.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

OrganizerNote _note(int index, String text, {bool pinned = false}) =>
    OrganizerNote(
      id: 'note-$index',
      text: text,
      pinned: pinned,
      createdAt: DateTime(2026, 11, index + 1),
    );

@widgetbook.UseCase(
  name: 'Notes on your page',
  type: OrganizerPageNotesSection,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget organizerPageNotesSectionPreview(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'Notes on your page',
      catalogId: 'host.organizer_page_notes',
      children: [
        for (final (label, notes) in [
          ('None yet', <OrganizerNote>[]),
          (
            'One kept first',
            [
              _note(3, 'We meet at the north gate this week.', pinned: true),
              _note(2, 'Bring a light. The jetty path is dark after seven.'),
            ],
          ),
          (
            'No room for another',
            [for (var i = 5; i > 0; i -= 1) _note(i, 'Quiz night $i is on.')],
          ),
        ])
          WidgetbookPageStateCard(
            label: label,
            child: WidgetbookContentFrame(
              child: OrganizerPageNotesSection(
                notes: notes,
                onAdd: () {},
                onNote: (_) {},
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'A new note',
  type: OrganizerPageNoteScreen,
  path: '[P1 product surfaces]/Host/Organizer',
)
Widget organizerPageNoteScreenPreview(BuildContext context) =>
    const ProviderScope(
      child: OrganizerPageNoteScreen(organizerId: 'lantern-lane'),
    );

@widgetbook.UseCase(
  name: 'Notes',
  type: OrganizerPageNotesScreen,
  path: '[P1 product surfaces]/Host/Organizer',
)
Widget organizerPageNotesScreenPreview(BuildContext context) =>
    const ProviderScope(child: OrganizerPageNotesScreen());
