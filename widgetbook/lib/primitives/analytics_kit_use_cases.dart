import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Ready, partial and missing data',
  type: CatchBanner,
  path: '[Core primitives]/Analytics kit',
)
Widget catchBannerSourceReadinessStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Source readiness messages',
      catalogId: 'catch.banner',
      children: [
        CatchBanner(
          tone: CatchBannerTone.success,
          icon: CatchIcons.success,
          message: 'Attendance data is ready.',
        ),
        CatchBanner(
          tone: CatchBannerTone.warning,
          icon: CatchIcons.warning,
          message: 'Recent bookings are still being counted.',
        ),
        CatchBanner(
          tone: CatchBannerTone.warning,
          icon: CatchIcons.error,
          message:
              'Revenue is unavailable until a payment account is connected.',
        ),
      ],
    );
