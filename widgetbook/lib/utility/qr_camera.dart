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
