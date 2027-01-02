import 'package:catch_pages/profile/profile_surface/profile_surface.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Preview, public and catches',
  type: ProfileSurface,
  path: '[P1 product surfaces]/Profiles/Sections',
)
Widget profileSurfaceStates(BuildContext context) =>
    WidgetbookProfileProfileCatalog(
      title: 'ProfileSurface',
      contractId: 'section.profile.surface',
      children: [
        for (final mode in ProfileSurfaceMode.values)
          WidgetbookProfileStateCard(
            label: mode.name,
            child: WidgetbookProfileSectionFrame(
              height: WidgetbookPreviewLayout.profilePhonePreviewHeight,
              child: ProfileSurface(
                profile: ProfileSurfaceFixtures.targetPublicProfile,
                mode: mode,
              ),
            ),
          ),
      ],
    );
