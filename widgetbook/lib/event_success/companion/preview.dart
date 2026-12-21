import 'package:material_ui/material_ui.dart';

import '../../preview_layout_contracts.dart';
import '../../support/widgetbook_harness.dart';

class WidgetbookCompanionDeviceFrame extends StatelessWidget {
  const WidgetbookCompanionDeviceFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      WidgetbookViewportFrame.constrainedDevice(
        size: const Size(
          WidgetbookPreviewLayout.phoneChromeWidth,
          WidgetbookPreviewLayout.profilePhonePreviewHeight,
        ),
        child: child,
      );
}
