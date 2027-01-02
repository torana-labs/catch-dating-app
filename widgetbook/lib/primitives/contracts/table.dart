// The layout's annotation names an internal owner.
// ignore_for_file: implementation_imports

import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_table_fit.dart';
import 'package:catch_ui/src/components/catch_table_layout.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

const widgetbookTableColumns = [
  CatchTableColumn(label: 'Item', flex: 5),
  CatchTableColumn(label: 'Status', flex: 3),
  CatchTableColumn(label: 'Owner', flex: 3),
];

List<Widget> widgetbookTableRows({bool longCopy = false}) => [
  CatchTableRow.cells(
    cells: [
      CatchTableCell.title(
        longCopy
            ? 'A very long record title that should ellipsize cleanly'
            : 'Venue deposit',
      ),
      const CatchTableCell.badge(
        CatchBadge(label: 'Paid', tone: CatchBadgeTone.success),
      ),
      const CatchTableCell.text('Finance', tone: CatchTableCellTone.secondary),
    ],
  ),
  const CatchTableRow.cells(
    cells: [
      CatchTableCell.title('Sound check'),
      CatchTableCell.badge(
        CatchBadge(label: 'Review', tone: CatchBadgeTone.warning),
      ),
      CatchTableCell.text('Ops', tone: CatchTableCellTone.secondary),
    ],
  ),
];

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTable,
  path: '[Core primitives]/Data display',
)
Widget catchTableContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchTable',
    contractId: 'catch.table',
    states: const ['populated', 'partial-columns', 'long-copy', 'large-text'],
    children: [
      WidgetbookContractStateCard(
        label: 'populated',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTable(
            columns: widgetbookTableColumns,
            children: widgetbookTableRows(),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'partial-columns',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTable(
            columns: const [
              CatchTableColumn(label: 'Item', flex: 5),
              CatchTableColumn(label: 'Status', flex: 3),
              CatchTableColumn(label: '', flex: 3),
            ],
            children: widgetbookTableRows(),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'long-copy',
        child: SizedBox(
          width: WidgetbookPreviewLayout.wideContractWidth,
          child: CatchTable(
            columns: widgetbookTableColumns,
            children: widgetbookTableRows(longCopy: true),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTableLayout,
  path: '[Core primitives]/Data display',
)
Widget catchTableLayoutContractStates(BuildContext context) {
  Widget table(double labelScale) => SizedBox(
    width: WidgetbookPreviewLayout.wideContractWidth,
    child: CatchTableLayout(
      fit: CatchTableFit(
        columns: widgetbookTableColumns,
        labelScale: labelScale,
      ),
      children: widgetbookTableRows(),
    ),
  );

  return WidgetbookContractFrame(
    title: 'CatchTableLayout',
    contractId: 'catch.table.layout',
    states: const ['default', 'large-text'],
    children: [
      WidgetbookContractStateCard(label: 'default', child: table(1)),
      WidgetbookContractStateCard(
        label: 'large-text',
        description: 'Every label shrinks alike, here to one and a half times.',
        child: table(1.5),
      ),
    ],
  );
}
