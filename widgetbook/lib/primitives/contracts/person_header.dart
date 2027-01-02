import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPersonHeader,
  path: '[Core primitives]/Rows',
)
Widget catchPersonHeaderContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'Who a page is about',
      contractId: 'catch.person_avatar.header',
      states: ['beside', 'media', 'status', 'actions'],
      children: [
        CatchPersonHeader(
          name: 'Asha Rao',
          line: '29 · Woman · Indore',
          about: 'Quiz team captain and slow runner.',
          note: 'Only hosts of your events see your number.',
          actions: [
            CatchButton(label: 'Edit profile', onPressed: widgetbookNoop),
          ],
        ),
        CatchPersonHeader(
          name: 'Dev Shah',
          status: 'Withdrawn',
          line: '+91 98765 43210',
        ),
        CatchPersonHeader(
          media: AspectRatio(
            aspectRatio: 4 / 5,
            child: CatchImageFallbackSurface(),
          ),
          kicker: 'Met on a run',
          name: 'Riya Sen, 31',
          line: 'Designer · Pune',
        ),
      ],
    );
