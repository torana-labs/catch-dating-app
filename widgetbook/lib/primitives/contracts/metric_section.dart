import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _metrics = [
  CatchMetricTile.stat(
    label: 'Bookings',
    value: '312',
    note: 'Up 18%',
    noteTone: CatchMetricTileTone.success,
  ),
  CatchMetricTile.stat(label: 'Ticket sales', value: '₹1.48L', note: 'Up 11%'),
  CatchMetricTile.stat(label: 'Came back', value: '41%'),
  CatchMetricTile.stat(label: 'Followers', value: '1,284'),
  CatchMetricTile.stat(label: 'Rating', value: '4.8', note: 'from 14 guests'),
];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMetricSection,
  path: '[Core primitives]/Data display',
)
Widget catchMetricSectionContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchMetricSection',
      contractId: 'catch.metric_strip.section',
      states: const ['two', 'three', 'four', 'five', 'wide', 'large-text'],
      children: [
        for (final (label, count) in const [
          ('two', 2),
          ('three', 3),
          ('four', 4),
          ('five', 5),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: CatchMetricSection(children: _metrics.sublist(0, count)),
          ),
        WidgetbookContractStateCard(
          label: 'wide',
          child: SizedBox(
            width: WidgetbookPreviewLayout.tabletChromeWidth,
            child: CatchRoot(
              theme: widgetbookThemeOf(context),
              size: CatchWindowSize.expanded,
              child: CatchMetricSection(children: _metrics.sublist(0, 4)),
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'large-text',
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: CatchMetricSection(children: _metrics.sublist(0, 2)),
          ),
        ),
      ],
    );
