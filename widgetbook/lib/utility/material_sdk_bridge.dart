import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';

@widgetbook.UseCase(
  name: 'Package content',
  type: MaterialSdkBridge,
  path: '[P3 utility surfaces]/App root',
)
Widget materialSdkBridgeState(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'MaterialSdkBridge',
    contractId: 'app.material_sdk_bridge',
    children: [
      WidgetbookPageStateCard(
        label: 'skeleton drawn by a package that builds SDK Material',
        child: MaterialSdkBridge(
          child: CatchSkeleton.content(
            child: CatchSection.containedFieldRows(
              title: 'Guest details',
              children: [
                CatchField.read(
                  copy: catchFieldCopy(context.l10n),
                  title: 'Name',
                  body: 'Guest name',
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
