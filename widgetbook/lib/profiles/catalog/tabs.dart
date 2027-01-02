import 'package:catch_consumer_app/profile/profile_editor.dart';
import 'package:catch_consumer_app/profile/widgets/profile_tab_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'fixtures.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Edit tab content states',
  type: ProfileTabBody,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profileTabContentStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'ProfileTabBody',
    contractId: 'screen.profile.edit_tab.content',
    children: [
      WidgetbookProfileStateCard(
        label: 'in a scrolling pane',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileExpandedPreviewHeight,
          child: CatchPane(
            child: ProfileTabBody(
              data: CatchData.ready(widgetbookProfileViewer),
              uploadState: widgetbookProfileIdlePhotoUploadState,
              saver: widgetbookProfileFieldSaver,
              onEditPhoto: (_) {},
              onReorderPhoto: (_) {},
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Connected edit tab',
  type: ProfileEditor,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profileEditorStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'ProfileEditor',
    contractId: 'screen.profile.edit_tab.content',
    children: [
      WidgetbookProfileStateCard(
        label: 'wired to the profile controllers',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileExpandedPreviewHeight,
          child: CatchPane(
            child: ProfileEditor(
              data: CatchData.ready(widgetbookProfileViewer),
              uploadState: widgetbookProfileIdlePhotoUploadState,
            ),
          ),
        ),
      ),
    ],
  );
}
