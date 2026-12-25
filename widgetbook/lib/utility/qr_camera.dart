import 'package:catch_pages/check_in/event_check_in_qr_viewport.dart';
import 'package:catch_platform/device/qr_camera_viewport.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';
import 'package:widgetbook_workspace/preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Camera states',
  type: QrCameraViewport,
  path: '[P3 utility surfaces]/Check-in',
)
Widget qrCameraViewportStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'QrCameraViewport',
    contractId: 'component.check_in.qr_camera',
    children: [
      for (final theme in CatchThemeMode.values)
        WidgetbookPageStateCard(
          label: 'inactive, ${theme.name}',
          description:
              'The camera is off: a quiet surface with the scan mark holds '
              'the frame. A live camera needs a device, so Widgetbook shows '
              'this state only.',
          child: CatchRoot(
            theme: theme,
            child: SizedBox.square(
              dimension: WidgetbookPreviewLayout.qrCameraPreviewExtent,
              child: QrCameraViewport(active: false, onCode: (_) {}),
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Reading event codes',
  type: EventCheckInQrViewport,
  path: '[P3 utility surfaces]/Check-in',
)
Widget eventCheckInQrViewport(BuildContext context) =>
    WidgetbookPageCatalogFrame(
      title: 'EventCheckInQrViewport',
      contractId: 'component.check_in.event_qr_viewport',
      children: [
        WidgetbookPageStateCard(
          label: 'camera',
          description:
              'The same camera, reading only event codes: a ticket is handed '
              'on once, and a venue code ends the scan. Without a camera it '
              'shows the frame.',
          child: SizedBox.square(
            dimension: WidgetbookPreviewLayout.qrCameraPreviewExtent,
            child: EventCheckInQrViewport(eventId: 'event-1', onResult: (_) {}),
          ),
        ),
      ],
    );
