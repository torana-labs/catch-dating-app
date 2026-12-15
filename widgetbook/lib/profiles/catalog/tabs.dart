import 'package:catch_dating_app/user_profile/presentation/widgets/profile_tab_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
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
        label: 'list body builder',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileExpandedPreviewHeight,
          child: ProfileTabBody(
            user: widgetbookProfileViewer,
            uploadState: widgetbookProfileIdlePhotoUploadState,
            builder: (context, children) => ListView(
              padding: CatchInsets.formEditBodyRelaxed,
              children: children,
            ),
          ),
        ),
      ),
    ],
  );
}
