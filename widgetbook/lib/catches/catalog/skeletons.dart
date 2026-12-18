import 'package:catch_consumer_app/catches/shared/profile_surface/profile_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Profile skeleton states',
  type: ProfileSurfaceSkeleton,
  path: '[P1 product surfaces]/Catches/Sections',
)
Widget profileSurfaceSkeletonStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'ProfileSurfaceSkeleton',
    contractId: 'screen.catches.profile.skeleton',
    children: [
      WidgetbookPageStateCard(
        label: 'default',
        child: WidgetbookCatchesDeviceFrame(child: ProfileSurfaceSkeleton()),
      ),
    ],
  );
}
