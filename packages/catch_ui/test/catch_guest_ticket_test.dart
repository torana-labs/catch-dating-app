import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

Widget _host(Widget child) => MaterialApp(
  home: CatchRoot(
    theme: CatchThemeMode.day,
    child: SingleChildScrollView(child: child),
  ),
);

CatchGuestTicket _ticket({
  String? code = 'LL-0627-QZ',
  CatchGuestTicketStatus status = CatchGuestTicketStatus.valid,
  String? statusLabel,
}) => CatchGuestTicket(
  title: 'Tuesday Trivia Night',
  format: CatchFormat.games,
  organiser: 'Lantern Lane Social',
  formatLabel: 'Trivia',
  facts: const [
    CatchGuestTicketFact(label: 'When', value: 'Tue 3 Nov'),
    CatchGuestTicketFact(label: 'Where', value: 'Harbour Room'),
  ],
  code: code,
  guest: 'Aanya Sharma',
  codeHint: 'Show this at the door',
  codeLabel: 'Ticket code',
  status: status,
  statusLabel: statusLabel,
);

void main() {
  testWidgets('a valid ticket draws its facts and the code as a QR', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_ticket()));

    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    expect(find.text('Lantern Lane Social · Trivia'), findsOneWidget);
    expect(find.text('Harbour Room'), findsOneWidget);
    expect(find.text('LL-0627-QZ'), findsOneWidget);
    expect(find.text('Show this at the door'), findsOneWidget);
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.size, CatchLayout.guestTicketQrExtent);
    expect(qr.semanticsLabel, 'Ticket code');
    expect(find.byType(CatchTicketDivider), findsOneWidget);
    expect(find.byType(CatchBadge), findsNothing);
  });

  testWidgets('without a code the ticket ends at its facts', (tester) async {
    await tester.pumpWidget(_host(_ticket(code: null)));

    expect(find.byType(QrImageView), findsNothing);
    expect(find.byType(CatchTicketDivider), findsNothing);
    expect(find.text('Show this at the door'), findsNothing);
  });

  testWidgets('a used ticket fades its code and carries a badge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(_ticket(status: CatchGuestTicketStatus.used, statusLabel: 'Used')),
    );

    final fade = tester.widget<Opacity>(
      find.ancestor(
        of: find.byType(QrImageView),
        matching: find.byType(Opacity),
      ),
    );
    expect(fade.opacity, CatchOpacity.guestTicketSpentCode);
    expect(find.widgetWithText(CatchBadge, 'Used'), findsOneWidget);
  });
}
