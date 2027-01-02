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
        'two-actions',
        'read-only',
        'badge',
        'selected',
        'no-name',
        'pick',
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
            CatchPersonRow(
              name: 'Kavya Nair',
              support: 'Left the second bar at 9:40 PM',
              action: CatchRowEndAction(
                label: 'Back',
                onPressed: widgetbookNoop,
              ),
              secondAction: CatchRowEndAction(
                label: 'Call',
                onPressed: widgetbookNoop,
              ),
            ),
            CatchPersonRow(name: 'Manan Iyer'),
            CatchPersonRow(
              name: 'Sunday Runners',
              square: true,
              preview: 'See you all at the lake at seven, and bring water',
              value: '9:40 PM',
              emphasis: CatchIndexRowEmphasis.unread,
              onTap: widgetbookNoop,
            ),
            CatchPersonRow(name: null, support: 'Removed Sun 18 Oct'),
          ],
        ),
        CatchSection(
          title: 'Move together',
          children: [
            CatchPersonRow.pick(
              name: 'Tara Menon',
              support: 'Plays most weeks',
              selected: true,
              onChanged: _ignore,
            ),
            CatchPersonRow.pick(
              name: 'Kabir Rao',
              selected: false,
              onChanged: _ignore,
            ),
            CatchPersonRow.pick(
              name: 'Ishita Rao',
              support: 'Already moved',
              selected: false,
              onChanged: null,
            ),
          ],
        ),
      ],
    );

void _ignore(bool _) {}
