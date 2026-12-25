import 'package:catch_pages/organizer/organizer_host_identity_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';

@widgetbook.UseCase(
  name: 'Tag wrap states',
  type: OrganizerTagList,
  path: '[Club Discovery]/Atoms',
)
Widget organizerTagWrapStates(BuildContext context) {
  return WidgetbookScrollCatalogFrame(
    title: 'OrganizerTagList',
    catalogId: 'atom.club.tag_wrap',
    children: [
      const WidgetbookPageStateCard(
        label: 'brand tags',
        child: OrganizerTagList(
          tags: ['running', 'coffee', 'new members', 'sunrise'],
        ),
      ),
      const WidgetbookPageStateCard(
        label: 'neutral mixed case',
        child: OrganizerTagList(
          tags: ['coffee', 'first timers'],
          tone: CatchBadgeTone.neutral,
        ),
      ),
    ],
  );
}
