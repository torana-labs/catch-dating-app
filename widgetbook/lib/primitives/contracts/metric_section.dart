// The layout inside a number tile is the kit's own, so this page imports it directly.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_metric_layout.dart';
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

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMetricLayout,
  path: '[Core primitives]/Data display',
)
Widget catchMetricLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchMetricLayout',
      contractId: 'catch.metric_strip.layout',
      states: const ['default'],
      children: const [
        WidgetbookContractStateCard(
          label: 'default',
          description: 'A label, its number and a note, as a tile holds them.',
          child: CatchMetricLayout(
            children: [
              CatchText('Came', variant: CatchTextVariant.labelKicker),
              CatchText(
                '26',
                variant: CatchTextVariant.displayTitle,
                numeric: true,
              ),
              CatchText('of 34', variant: CatchTextVariant.labelKicker),
            ],
          ),
        ),
      ],
    );

const _lists = [
  CatchOption(value: 'booked', label: 'Booked', count: 34),
  CatchOption(value: 'asked', label: 'Asked', count: 3),
  CatchOption(value: 'waitlist', label: 'Waitlist', count: 8),
  CatchOption(value: 'cancelled', label: 'Cancelled', count: 2),
];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMetricPicker,
  path: '[Core primitives]/Selection',
)
Widget catchMetricPickerContractStates(BuildContext context) {
  CatchMetricPicker<String> filter(List<CatchOption<String>> options) =>
      CatchMetricPicker<String>(
        selected: options.first.value,
        label: 'Show',
        onChanged: widgetbookIgnoreString,
        options: options,
      );
  return WidgetbookContractFrame(
    title: 'CatchMetricPicker',
    contractId: 'catch.metric_strip.picker',
    states: const ['four', 'two', 'unknown-count', 'two-lines', 'large-text'],
    children: [
      for (final (label, options) in [
        ('four', _lists),
        ('two', _lists.sublist(0, 2)),
        (
          'unknown-count',
          const [
            CatchOption(value: 'booked', label: 'Booked', count: 34),
            CatchOption(value: 'asked', label: 'Asked'),
          ],
        ),
        (
          'two-lines',
          const [
            CatchOption(value: 'waiting', label: 'Waiting for ID', count: 12),
            CatchOption(value: 'sent', label: 'Sent to the hotel', count: 40),
            CatchOption(value: 'wrong', label: 'Cannot be read', count: 1),
            CatchOption(value: 'all', label: 'Everyone', count: 53),
          ],
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          child: WidgetbookContractFieldWidth(child: filter(options)),
        ),
      WidgetbookContractStateCard(
        label: 'large-text',
        child: WidgetbookContractFieldWidth(
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: filter(_lists),
          ),
        ),
      ),
    ],
  );
}
