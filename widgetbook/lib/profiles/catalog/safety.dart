import 'package:catch_pages/profile/public_profile_screen.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_safety/domain/person_report_reason.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Safety action states',
  type: PublicProfileScreen,
  path: '[P1 product surfaces]/Profiles',
)
Widget publicProfileSafetyActionStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'Public profile safety actions',
    contractId: 'screen.profile.public safety',
    children: [
      WidgetbookProfileStateCard(
        label: 'route overflow actions',
        child: const WidgetbookProfileDeviceFrame(
          child: WidgetbookProfilePublicProfileRouteScope(),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'report sheet',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileWidePreviewExtent,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PublicProfileReportSheet(
              profileName: widgetbookProfileTargetProfile.name,
            ),
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'block confirmation dialog',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileWidePreviewExtent,
          child: _BlockDialogPreview(profile: widgetbookProfileTargetProfile),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'report mutation failure',
        child: const WidgetbookProfileDeviceFrame(
          child: WidgetbookProfilePublicProfileRouteScope(
            mutationMode:
                WidgetbookProfilePublicProfileMutationMode.reportError,
          ),
        ),
      ),
      WidgetbookProfileStateCard(
        label: 'block mutation failure',
        child: const WidgetbookProfileDeviceFrame(
          child: WidgetbookProfilePublicProfileRouteScope(
            mutationMode: WidgetbookProfilePublicProfileMutationMode.blockError,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Report sheet',
  type: PublicProfileReportSheet,
  path: '[P1 product surfaces]/Profiles',
)
Widget publicProfileReportSheetStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'PublicProfileReportSheet',
    contractId: 'component.profile.public_report_sheet',
    children: [
      WidgetbookProfileStateCard(
        label: 'reason picker',
        child: WidgetbookProfileSectionFrame(
          height: WidgetbookPreviewLayout.profileWidePreviewExtent,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PublicProfileReportSheet(
              profileName: widgetbookProfileTargetProfile.name,
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Report sheet',
  type: PersonReportSheet,
  path: '[P1 product surfaces]/Safety',
)
Widget personReportSheetStates(BuildContext context) {
  return WidgetbookProfileProfileCatalog(
    title: 'PersonReportSheet',
    contractId: 'catch.sheet.person_report',
    children: [
      for (final (label, onSend) in [
        ('pick a reason and send', (PersonReportReason _) async {}),
        (
          'a report that does not go out',
          (PersonReportReason _) async => throw StateError('No answer'),
        ),
      ])
        WidgetbookProfileStateCard(
          label: label,
          child: WidgetbookProfileSectionFrame(
            height: WidgetbookPreviewLayout.profileWidePreviewExtent,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: PersonReportSheet(
                name: widgetbookProfileTargetProfile.name,
                onSend: onSend,
              ),
            ),
          ),
        ),
    ],
  );
}

class _BlockDialogPreview extends StatelessWidget {
  const _BlockDialogPreview({required this.profile});

  final PublicProfile profile;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CatchDialog<bool>.confirmation(
        title: 'Block ${profile.name}?',
        message:
            'You will stop seeing each other in chats, matches, Catches, and '
            'future event slots where the other person is already booked.',
        actions: const [
          CatchDialogAction(label: 'Cancel', value: false),
          CatchDialogAction(label: 'Block', value: true, isDestructive: true),
        ],
      ),
    );
  }
}
