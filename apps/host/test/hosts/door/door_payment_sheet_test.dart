import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_host_app/door/door_payment_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/door_payment.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _receipt = DoorPaymentReceipt(
  paymentId: 'ap_1',
  alreadyRecorded: false,
  referenceLooksRight: true,
);

class _Opened {
  final sent = <DoorPaymentEntry>[];
  Object? failure;
  RecordedDoorPayment? result;
}

Future<_Opened> _open(
  WidgetTester tester, {
  int? paidMinor,
  String currency = 'NPR',
}) async {
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = _Opened();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: Builder(
          builder: (context) => CatchButton(
            label: 'Open',
            onPressed: () async {
              opened.result = await showCatchBottomSheet<RecordedDoorPayment>(
                context: context,
                builder: (context) => DoorPaymentSheet(
                  guest: HostDoorGuest(
                    attendeeId: 'tm',
                    name: 'Tara Menon',
                    status: HostDoorGuestStatus.arriving,
                    paidMinor: paidMinor,
                    paidCurrency: paidMinor == null ? null : currency,
                  ),
                  currency: currency,
                  suggestedMinor: 50000,
                  onRecord: (entry) async {
                    opened.sent.add(entry);
                    if (opened.failure case final failure?) throw failure;
                    return _receipt;
                  },
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpFeatureUi(tester);
  return opened;
}

Finder _input(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(EditableText),
);

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('door-payment-save')));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('cash starts at the ticket price and asks for no reference', (
    tester,
  ) async {
    final opened = await _open(tester);

    expect(find.text('Tara Menon'), findsOneWidget);
    expect(_input('door-payment-reference'), findsNothing);
    await _save(tester);

    final entry = opened.sent.single;
    expect(entry.method, DoorPaymentMethod.cash);
    expect(entry.amountMinor, 50000);
    expect(entry.currency, 'NPR');
    expect(entry.reference, isNull);
    expect(opened.result?.receipt.paymentId, 'ap_1');
  });

  testWidgets('a transfer uses the catalog name and needs its reference', (
    tester,
  ) async {
    final opened = await _open(tester);

    await tester.tap(find.text('Bank or wallet QR'));
    await pumpFeatureUi(tester);
    expect(find.text('Transaction ID'), findsOneWidget);
    await _save(tester);
    expect(opened.sent, isEmpty);
    expect(
      find.text("Enter the reference from the guest's app."),
      findsOneWidget,
    );

    await tester.enterText(_input('door-payment-reference'), ' TX-1029 ');
    await _save(tester);
    expect(opened.sent.single.method, DoorPaymentMethod.localTransfer);
    expect(opened.sent.single.reference, 'TX-1029');
  });

  testWidgets('a guest who has paid starts with no amount and a warning', (
    tester,
  ) async {
    final opened = await _open(tester, paidMinor: 50000);

    expect(
      find.byKey(const ValueKey<String>('door-payment-already')),
      findsOneWidget,
    );
    await _save(tester);
    expect(opened.sent, isEmpty);
    expect(find.text('Enter the amount you took.'), findsOneWidget);
  });

  testWidgets('a failed send stays open with what was typed, to send again', (
    tester,
  ) async {
    final opened = await _open(tester);
    await tester.enterText(_input('door-payment-amount'), '750.50');
    opened.failure = const DoorPaymentAlreadyRecordedException();
    await _save(tester);

    expect(
      find.byKey(const ValueKey<String>('door-payment-error')),
      findsOneWidget,
    );
    expect(opened.result, isNull);

    opened.failure = null;
    await _save(tester);
    expect(opened.sent.map((entry) => entry.amountMinor), [75050, 75050]);
    expect(opened.result?.entry.amountMinor, 75050);
  });
}
