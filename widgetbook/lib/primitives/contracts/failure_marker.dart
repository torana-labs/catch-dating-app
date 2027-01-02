// The case names its internal owner; construction uses the public notice.
// ignore_for_file: implementation_imports

import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_failure_marker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchFailureMarker,
  path: '[Core primitives]/Feedback',
)
Widget catchFailureMarkerContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'A failed read on screen',
      contractId: 'catch.error_state.failure_marker',
      states: const ['failed', 'other'],
      children: [
        WidgetbookContractStateCard(
          label: 'failed',
          description: 'The app’s frame stays quiet: the piece says it.',
          child: CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: 'We couldn’t load your reviews.',
            actions: const [
              CatchNoticeAction.reload(
                label: 'Try again',
                onPressed: widgetbookNoop,
              ),
            ],
          ),
        ),
        WidgetbookContractStateCard(
          label: 'other',
          description: 'A failed save is not a failed read.',
          child: CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: 'We couldn’t save your reply.',
            actions: const [
              CatchNoticeAction(label: 'Save again', onPressed: widgetbookNoop),
            ],
          ),
        ),
      ],
    );
