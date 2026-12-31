import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMenu,
  path: '[Core primitives]/Navigation',
)
Widget catchMenuContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchMenu',
    contractId: 'catch.menu',
    states: const [
      'default',
      'action-row',
      'choice-row',
      'choice-row-selected',
      'disabled-row',
      'danger-row',
      'with-icons',
      'with-sublabels',
      'sectioned',
      'scrolling',
      'compact-selection-sheet',
      'anchored-selection',
      'anchored-trigger',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'anchored-trigger',
        child: CatchMenu<String>.anchored(
          items: const [CatchMenuItem(value: 'share', label: 'Share')],
          builder: (context, controller, child) =>
              CatchButton.text(label: 'Open menu', onPressed: controller.open),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'panel rows',
        child: CatchMenu<String>(
          width: WidgetbookPreviewLayout.mediumComponentWidth,
          onSelected: (value, _) => widgetbookIgnoreString(value),
          items: [
            CatchMenuItem(
              value: 'share',
              label: 'Share card',
              sublabel: 'Send the event link',
              icon: CatchIcons.share,
            ),
            CatchMenuItem(
              value: 'going',
              label: 'Going',
              selected: true,
              variant: CatchMenuItemVariant.choice,
              icon: CatchIcons.success,
              startsSection: true,
            ),
            CatchMenuItem(
              value: 'host-only',
              label: 'Host controls',
              enabled: false,
              icon: CatchIcons.locked,
            ),
            CatchMenuItem(
              value: 'remove',
              label: 'Remove from event',
              danger: true,
              icon: CatchIcons.delete,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'command overflow',
        child: CatchActionMenu<String>(
          tooltip: 'More actions',
          onSelected: widgetbookIgnoreString,
          items: [
            CatchActionMenuItem(
              value: 'share',
              label: 'Share',
              icon: CatchIcons.share,
            ),
            CatchActionMenuItem(
              value: 'report',
              label: 'Report',
              sublabel: 'Send to safety',
              icon: CatchIcons.flag,
            ),
            CatchActionMenuItem(
              value: 'block',
              label: 'Block',
              icon: CatchIcons.block,
              isDestructive: true,
            ),
          ],
        ),
      ),
    ],
  );
}
