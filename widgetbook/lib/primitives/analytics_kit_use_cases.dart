import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Ready, partial and missing data',
  type: CatchNotice,
  path: '[Core primitives]/Analytics kit',
)
Widget catchNoticeSourceReadinessStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Source readiness messages',
      catalogId: 'catch.notice',
      children: [
        CatchNotice.inline(
          tone: CatchNoticeTone.success,
          body: 'Attendance data is ready.',
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.warning,
          body: 'Recent bookings are still being counted.',
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.warning,
          body: 'Revenue is unavailable until a payment account is connected.',
        ),
      ],
    );
