import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchToolRow,
  path: '[Core primitives]/Actions',
)
Widget catchToolRowContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolRow',
    contractId: 'catch.button.tool_row',
    states: const ['tools', 'with-filter-chip', 'two-lines'],
    children: [
      WidgetbookContractStateCard(
        label: 'tools',
        child: CatchToolRow(
          children: [
            CatchToolButton(
              label: 'Newest first',
              icon: CatchIcons.sort,
              onPressed: widgetbookNoop,
            ),
            CatchToolButton(
              label: 'Filters',
              icon: CatchIcons.filters,
              onPressed: widgetbookNoop,
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-filter-chip',
        description: 'The view on the left, a one-tap filter after it.',
        child: CatchToolRow(
          children: [
            CatchToolMenu<String>(
              options: const [
                CatchOption(value: 'people', label: 'People'),
                CatchOption(value: 'households', label: 'Households'),
              ],
              selected: 'households',
              onChanged: (_) {},
            ),
            CatchChip.selectable(
              label: 'No reply',
              selected: false,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'two-lines',
        child: SizedBox(
          width: WidgetbookPreviewLayout.compactItemWidth * 2,
          child: CatchToolRow(
            children: [
              CatchToolButton(
                label: 'Stop picking',
                icon: CatchIcons.close,
                onPressed: widgetbookNoop,
              ),
              CatchToolButton(
                label: 'Pick all',
                icon: CatchIcons.selected,
                onPressed: widgetbookNoop,
              ),
              CatchToolButton(
                label: 'Filters',
                icon: CatchIcons.filters,
                count: 2,
                onPressed: widgetbookNoop,
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchToolButton,
  path: '[Core primitives]/Actions',
)
Widget catchToolButtonContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolButton',
    contractId: 'catch.button.tool',
    states: const ['default', 'counted', 'disabled', 'loading'],
    children: [
      for (final (state, count, onPressed, status) in [
        ('default', 0, widgetbookNoop, CatchButtonStatus.idle),
        ('counted', 2, widgetbookNoop, CatchButtonStatus.idle),
        ('disabled', 0, null, CatchButtonStatus.idle),
        ('loading', 0, widgetbookNoop, CatchButtonStatus.loading),
      ])
        WidgetbookContractStateCard(
          label: state,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchToolButton(
              label: 'Filters',
              icon: CatchIcons.filters,
              count: count,
              status: status,
              onPressed: onPressed,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchToolMenu,
  path: '[Core primitives]/Actions',
)
Widget catchToolMenuContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchToolMenu',
    contractId: 'catch.button.tool_menu',
    states: const ['closed', 'floating'],
    children: [
      WidgetbookContractStateCard(
        label: 'closed',
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchToolMenu<String>(
            options: const [
              CatchOption(value: 'people', label: 'People'),
              CatchOption(value: 'households', label: 'Households'),
            ],
            selected: 'people',
            onChanged: (_) {},
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'floating',
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: CatchToolMenu<int>.floating(
            icon: CatchIcons.nearMe,
            options: const [
              CatchOption(value: 0, label: 'Any distance'),
              CatchOption(value: 5, label: 'Within 5 km'),
            ],
            selected: 5,
            semanticsLabel: 'Distance, within 5 km',
            onChanged: (_) {},
          ),
        ),
      ),
    ],
  );
}
