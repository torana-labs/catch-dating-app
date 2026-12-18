import 'package:catch_platform/device/catch_qr_camera.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchQrCamera,
  path: '[Core primitives]/Media',
)
Widget catchQrCameraContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchQrCamera',
    contractId: 'catch.qr_camera',
    states: const ['inactive', 'night'],
    children: [
      WidgetbookContractStateCard(
        label: 'inactive',
        description:
            'The camera is off: a quiet surface with the scan mark holds the '
            'frame. A live camera needs a device, so Widgetbook shows this '
            'state only.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: SizedBox.square(
            dimension: CatchSpacing.s16 * 3,
            child: CatchQrCamera(active: false, onCode: (_) {}),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'The placeholder follows the theme.',
        child: CatchRoot(
          theme: CatchThemeMode.night,
          child: SizedBox.square(
            dimension: CatchSpacing.s16 * 3,
            child: CatchQrCamera(active: false, onCode: (_) {}),
          ),
        ),
      ),
    ],
  );
}
