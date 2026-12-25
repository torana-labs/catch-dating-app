import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchBarIndicator,
  path: '[Core primitives]/Data display',
)
Widget catchMiniBarChartContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchBarIndicator',
      contractId: 'catch.mini_bar_chart',
      states: const ['default', 'zero-values', 'color-override'],
      children: [
        for (final value in [0, 2, 8, 12])
          WidgetbookContractStateCard(
            label: value == 0 ? 'zero-values' : 'default',
            child: SizedBox(
              width: WidgetbookPreviewLayout.barMeterWidth,
              height: WidgetbookPreviewLayout.barMeterHeight,
              child: CatchBarIndicator(value: value, maxValue: 8),
            ),
          ),
        WidgetbookContractStateCard(
          label: 'color-override',
          child: SizedBox(
            width: WidgetbookPreviewLayout.barMeterWidth,
            height: WidgetbookPreviewLayout.barMeterHeight,
            child: CatchBarIndicator(
              value: 4,
              maxValue: 8,
              filledColor: CatchTokens.of(context).primary,
              emptyColor: CatchTokens.of(context).primarySoft,
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMetricTile,
  path: '[Core primitives]/Data display',
)
Widget catchMetricStripCellContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchMetricTile',
    contractId: 'catch.metric_strip',
    states: const ['stat', 'stat-note-tone'],
    children: [
      const WidgetbookContractStateCard(
        label: 'stat',
        description: 'The system Stat: two in an equal row.',
        child: SizedBox(
          width: WidgetbookPreviewLayout.standardContractWidth,
          child: CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              CatchMetricTile.stat(label: 'Ticket sales', value: '₹1.48L'),
              CatchMetricTile.stat(
                label: 'Came back',
                value: '41%',
                note: 'of guests rebooked',
              ),
            ],
          ),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'stat-note-tone',
        description: 'A note in the success, warning or danger tone.',
        child: SizedBox(
          width: WidgetbookPreviewLayout.standardContractWidth,
          child: CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              CatchMetricTile.stat(
                label: 'Bookings',
                value: '312',
                note: 'Up 18%',
                noteTone: CatchMetricTileTone.success,
              ),
              CatchMetricTile.stat(
                label: 'No-shows',
                value: '9%',
                note: 'Up 3%',
                noteTone: CatchMetricTileTone.danger,
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Quiet register',
  type: CatchMetricTile,
  path: '[Core primitives]/Data display',
)
Widget catchMetricTileQuietRegister(BuildContext context) {
  Widget quiet(Widget child) => CatchRoot(
    theme: CatchThemeMode.day,
    size: CatchWindowSize.compact,
    register: CatchRegister.quiet,
    child: child,
  );
  return WidgetbookContractFrame(
    title: 'CatchMetricTile · quiet register',
    contractId: 'catch.metric_strip',
    states: const ['stat'],
    children: [
      WidgetbookContractStateCard(
        label: 'stat',
        description:
            'The system Stat: a tile at 28, inline in its section role at 20.',
        child: quiet(
          const SizedBox(
            width: WidgetbookPreviewLayout.standardContractWidth,
            child: CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              children: [
                CatchMetricTile.stat(label: 'Ticket sales', value: '₹1.48L'),
                CatchMetricTile.stat(
                  label: 'Paid',
                  value: '₹998',
                  mode: CatchMetricTileMode.plain,
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
