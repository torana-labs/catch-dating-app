// The case names its internal owner; construction uses the two states.
// ignore_for_file: implementation_imports

import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_state_layout.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchStateLayout,
  path: '[Core primitives]/Feedback',
)
Widget catchStateLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'Empty and failed',
      contractId: 'catch.empty_state.layout',
      states: const ['empty', 'failed'],
      children: [
        WidgetbookContractStateCard(
          label: 'empty',
          child: CatchEmptyState(
            icon: CatchIcons.receipt,
            title: 'No payments yet',
            message: 'What you pay for an event shows here.',
            actions: const [
              CatchButton(label: 'Find an event', onPressed: widgetbookNoop),
            ],
          ),
        ),
        const WidgetbookContractStateCard(
          label: 'failed',
          child: CatchErrorState(
            title: 'Your payments didn’t load',
            message: 'Check your connection and try again.',
            retryLabel: 'Try again',
            onRetry: widgetbookNoop,
            mode: CatchErrorStateMode.inline,
          ),
        ),
      ],
    );
