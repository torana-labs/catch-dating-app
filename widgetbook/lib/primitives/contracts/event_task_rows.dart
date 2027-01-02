import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchEventRow,
  path: '[Core primitives]/Rows',
)
Widget catchEventRowContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'One event in a list',
      contractId: 'catch.index_row.event',
      states: ['opens', 'status', 'meter', 'action', 'selected', 'read-only'],
      children: [
        CatchSection(
          title: 'This week',
          children: [
            CatchEventRow(
              title: 'Morning run',
              date: CatchIndexRowDate(
                day: 'Sun',
                date: '4',
                format: CatchFormat.run,
              ),
              support: '6:30 AM · 32 of 40 booked',
              meter: CatchIndexRowProgress(value: 32, max: 40, label: 'Booked'),
              onTap: widgetbookNoop,
            ),
            CatchEventRow(
              title: 'Long table supper',
              date: CatchIndexRowDate(
                day: 'Tue',
                date: '6',
                format: CatchFormat.dinner,
              ),
              support: '8:00 PM · 14 of 14 booked',
              status: 'Full',
              selected: true,
              onTap: widgetbookNoop,
            ),
            CatchEventRow(
              title: 'Rooftop quiz and a name long enough for two lines',
              date: CatchIndexRowDate(day: 'Wed', date: '7'),
              support: '7:30 PM',
              status: 'Canceled',
              statusTone: CatchIndexRowTone.danger,
              onTap: widgetbookNoop,
            ),
            CatchEventRow(
              title: 'Court doubles',
              date: CatchIndexRowDate(day: 'Fri', date: '9'),
              support: '7:00 PM',
              onTap: null,
            ),
            CatchEventRow(
              title: 'A wedding by the lake',
              date: CatchIndexRowDate(day: 'Nov', date: '14'),
              support: 'Bring it back by Sun 15 Nov',
              action: CatchRowEndAction(
                label: 'Restore',
                onPressed: widgetbookNoop,
              ),
              onTap: widgetbookNoop,
            ),
          ],
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchReviewRow,
  path: '[Core primitives]/Rows',
)
Widget catchReviewRowContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'One review in a list',
      contractId: 'catch.index_row.review',
      states: ['with-reply', 'opens', 'words-only', 'no-text'],
      children: [
        CatchSection(
          title: 'What people say',
          children: [
            CatchReviewRow(
              title: 'Neha',
              stars: '5 stars',
              badge: CatchIndexRowBadge(
                label: 'Booked here',
                tone: CatchBadgeTone.success,
              ),
              body: 'Friendly hosts and clear routes.',
              date: 'May 2026',
              reply: 'Mira replied: See you Sunday, Neha.',
              onTap: null,
            ),
            CatchReviewRow(
              title: 'Tuesday quiz',
              support: 'Tue 2 Jun · Bandra',
              stars: '4 stars',
              body: 'A table of strangers that turned into a team.',
              onTap: widgetbookNoop,
            ),
            CatchReviewRow(
              title: 'Tara',
              stars: '1 star',
              body: 'The room was too loud to talk.',
              onTap: null,
            ),
            CatchReviewRow(title: 'A guest', stars: '4 stars', onTap: null),
          ],
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTaskRow,
  path: '[Core primitives]/Rows',
)
Widget catchTaskRowContractStates(BuildContext context) =>
    const WidgetbookContractFrame(
      title: 'One thing that waits for someone',
      contractId: 'catch.index_row.task',
      states: ['opens', 'action', 'tones', 'no-dot'],
      children: [
        CatchSection(
          title: 'Needs you',
          children: [
            CatchTaskRow(
              title: 'Two refunds to confirm',
              support: 'The oldest is due on Friday',
              tone: CatchIndexRowTone.warning,
              onTap: widgetbookNoop,
            ),
            CatchTaskRow.action(
              title: 'Photos are ready',
              support: 'Nobody has been told yet',
              tone: CatchIndexRowTone.info,
              action: CatchRowEndAction(
                label: 'Send',
                onPressed: widgetbookNoop,
              ),
            ),
            CatchTaskRow(
              title: 'Reminder not sent',
              tone: CatchIndexRowTone.danger,
              onTap: widgetbookNoop,
            ),
            CatchTaskRow(
              title: 'Tables are set',
              tone: CatchIndexRowTone.success,
              onTap: widgetbookNoop,
            ),
          ],
        ),
        CatchSection(
          title: 'To send by hand',
          children: [CatchTaskRow(title: 'Asha Rao', onTap: widgetbookNoop)],
        ),
      ],
    );
