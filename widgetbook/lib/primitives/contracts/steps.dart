import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchStepList,
  path: '[Core primitives]/Sections',
)
Widget catchStepRowListContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'CatchStepList',
    contractId: 'catch.journey_steps',
    states: ['numbered-trace', 'long-copy'],
    children: [
      WidgetbookContractStateCard(
        label: 'numbered-trace',
        child: CatchStepList(
          steps: [
            CatchStepRowData(title: 'Arrive'),
            CatchStepRowData(title: 'Check in'),
            CatchStepRowData(title: 'Start matching'),
          ],
        ),
      ),
      WidgetbookContractStateCard(
        label: 'long-copy',
        child: SizedBox(
          width: WidgetbookPreviewLayout.standardContractWidth,
          child: CatchStepList(
            steps: [
              CatchStepRowData(
                title:
                    'A longer step title that should wrap without pushing the trace out of alignment',
              ),
              CatchStepRowData(title: 'A concise final step'),
            ],
          ),
        ),
      ),
    ],
  );
}
