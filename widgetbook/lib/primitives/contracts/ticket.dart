import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _facts = [
  CatchTicketFact(label: 'When', value: 'Tue 3 Nov, 7:30 PM'),
  CatchTicketFact(label: 'Where', value: 'Harbour Room'),
  CatchTicketFact(label: 'Places', value: '2'),
];

CatchTicket _ticket({
  CatchTicketStatus status = CatchTicketStatus.valid,
  String? code = 'LL-0627-QZ',
  String? statusLabel,
}) => CatchTicket(
  title: 'Tuesday Trivia Night',
  format: CatchFormat.games,
  organiser: 'Lantern Lane Social',
  formatLabel: 'Trivia',
  facts: _facts,
  code: code,
  guest: 'Aanya Sharma + 1',
  codeHint: 'Show this at the door',
  codeLabel: 'Ticket code',
  status: status,
  statusLabel: statusLabel,
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTicket,
  path: '[Core primitives]/Tickets',
)
Widget catchTicketContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchTicket',
    contractId: 'catch.ticket',
    states: const ['valid', 'no-code', 'used', 'refunded', 'night'],
    children: [
      WidgetbookContractStateCard(
        label: 'valid',
        description:
            'The event in its format colour, three facts, then the '
            'code the door scans.',
        child: CatchRoot(theme: CatchThemeMode.day, child: _ticket()),
      ),
      WidgetbookContractStateCard(
        label: 'no-code',
        description: 'Before the code arrives the ticket ends at its facts.',
        child: CatchRoot(theme: CatchThemeMode.day, child: _ticket(code: null)),
      ),
      WidgetbookContractStateCard(
        label: 'used',
        description: 'A scanned ticket fades its code and says so.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: _ticket(status: CatchTicketStatus.used, statusLabel: 'Used'),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'refunded',
        description: 'A refunded ticket no longer admits its guest.',
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: _ticket(
            status: CatchTicketStatus.refunded,
            statusLabel: 'Refunded',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'night',
        description: 'The same ticket on the night ground.',
        child: CatchRoot(theme: CatchThemeMode.night, child: _ticket()),
      ),
    ],
  );
}
