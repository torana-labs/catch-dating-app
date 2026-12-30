import 'package:catch_host_app/organizer/page_edit_preview.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[P1 product surfaces]/Host/Organizer/Page preview';

final _organizer = HostOperationsFixtures.primaryOrganizer;

Widget _preview(PageEditDraft draft, {OrganizerPage? page}) => ProviderScope(
  overrides: [
    organizerPagePreviewProvider(
      _organizer.id,
    ).overrideWith((ref) async => page),
  ],
  child: OrganizerPageEditPreview(
    organizer: _organizer,
    draft: draft,
    onFinishDetails: widgetbookNoop,
  ),
);

@widgetbook.UseCase(
  name: 'With unsaved words',
  type: OrganizerPageEditPreview,
  path: _path,
)
Widget organizerPagePreviewTyped(BuildContext context) => _preview(
  PageEditDraft.of(_organizer).copyWith(
    name: 'Sea Face Socials',
    about: 'Easy runs, then coffee.',
    listed: true,
  ),
  page: buildOrganizerPage(
    _organizer,
    events: HostOperationsFixtures.eventsByOrganizer[_organizer.id] ?? const [],
  ),
);

@widgetbook.UseCase(
  name: 'Details missing',
  type: OrganizerPageEditPreview,
  path: _path,
)
Widget organizerPagePreviewMissing(BuildContext context) =>
    _preview(PageEditDraft.of(_organizer));
