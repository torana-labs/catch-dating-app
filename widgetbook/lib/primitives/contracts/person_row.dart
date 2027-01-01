import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPersonRow,
  path: '[Core primitives]/Rows',
)
Widget catchPersonRowContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'One person in a list',
      contractId: 'catch.index_row.person',
      states: [
        'opens',
        'value',
        'action',
        'read-only',
        'badge',
        'selected',
        'no-name',
      ],
      children: [
        CatchSection(
          title: 'People',
          children: [
            CatchPersonRow(
              name: 'Asha Rao',
              support: '6 nights · last on Tue 20 Oct',
              badge: CatchIndexRowBadge(
                label: 'Regular',
                tone: CatchBadgeTone.success,
              ),
              onTap: widgetbookNoop,
            ),
            CatchPersonRow(
              name: 'Dev Shah',
              support: 'See you on Sunday',
              value: '7:40',
              selected: true,
              onTap: widgetbookNoop,
            ),
            CatchPersonRow(
              name: 'Riya Sen',
              support: 'Blocked in a chat',
              action: CatchRowEndAction(
                label: 'Unblock',
                onPressed: widgetbookNoop,
              ),
            ),
            CatchPersonRow(name: 'Manan Iyer'),
            CatchPersonRow(name: null, support: 'Removed Sun 18 Oct'),
          ],
        ),
      ],
    );
