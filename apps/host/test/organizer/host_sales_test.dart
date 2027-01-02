import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_test_support/empty_host_sales.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/organizer/organizer_fixtures.dart';

Map<String, Object?> _view({Object? version = 1, String status = 'paid'}) => {
  'organizerId': 'lantern-lane',
  'paymentId': 'pp_1',
  'purpose': 'publicEvent',
  'month': '2026-12',
  'capturedAtMillis': DateTime.utc(2026, 12, 3, 13).millisecondsSinceEpoch,
  'currency': 'INR',
  'amountMinor': 120000,
  'refundedMinor': 0,
  'providerFeeMinor': 2832,
  'netMinor': 117168,
  'placeCount': 2,
  'status': status,
  'eventId': 'quiz-night',
  'itemName': 'Quiz night',
  'guestName': 'Asha Verma',
  'providerPaymentId': 'pay_test_1',
  'version': version,
};

void main() {
  group('HostSalesMonth', () {
    test('reads the month in India time', () {
      // 19:00 UTC on 31 Dec is 00:30 on 1 Jan in India.
      expect(
        HostSalesMonth.of(DateTime.utc(2026, 12, 31, 19)),
        const HostSalesMonth(2027, 1),
      );
      expect(const HostSalesMonth(2026, 3).key, '2026-03');
    });

    test('steps across years and lists trailing months oldest first', () {
      const january = HostSalesMonth(2027, 1);
      expect(january.previous, const HostSalesMonth(2026, 12));
      expect(const HostSalesMonth(2026, 12).next, january);
      expect(january.trailing(3).map((month) => month.key), [
        '2026-11',
        '2026-12',
        '2027-01',
      ]);
    });
  });

  group('HostSale.fromView', () {
    test('parses the server view', () {
      final sale = HostSale.fromView('lantern-lane', 'pp_1', _view());
      expect(sale.purpose, HostSalePurpose.publicEvent);
      expect(sale.status, HostSaleStatus.paid);
      expect(sale.amountMinor, 120000);
      expect(sale.netMinor, 117168);
      expect(sale.placeCount, 2);
      expect(sale.guestName, 'Asha Verma');
      expect(sale.providerPaymentId, 'pay_test_1');
      // Servers that don't send it yet owe nothing as far as the app knows.
      expect(sale.refundPendingMinor, 0);
      final owed = HostSale.fromView('lantern-lane', 'pp_1', {
        ..._view(),
        'refundPendingMinor': 120000,
      });
      expect(owed.refundPendingMinor, 120000);
    });

    test('refuses another organizer, another id or another version', () {
      expect(
        () => HostSale.fromView('other', 'pp_1', _view()),
        throwsFormatException,
      );
      expect(
        () => HostSale.fromView('lantern-lane', 'pp_2', _view()),
        throwsFormatException,
      );
      expect(
        () => HostSale.fromView('lantern-lane', 'pp_1', _view(version: 2)),
        throwsFormatException,
      );
    });
  });

  test('a summary nets refunds and provider fees out of sales', () {
    const summary = HostSalesSummary(
      month: HostSalesMonth(2026, 12),
      paymentCount: 3,
      placeCount: 5,
      amountMinor: 300000,
      refundedMinor: 50000,
      providerFeeMinor: 7080,
    );
    expect(summary.netMinor, 242920);
  });

  test('money prints rupees the Indian way and drops empty paise', () {
    expect(hostSalesMoney('en', 'INR', 14800000), '₹1,48,000');
    expect(hostSalesMoney('en', 'INR', 7075), '₹70.75');
  });

  test('money over a chart bar is short and never cut', () {
    expect(hostSalesCompactMoney('en', 'INR', 61000000), '₹6.1L');
    expect(hostSalesCompactMoney('en', 'INR', 38500000), '₹3.9L');
    expect(hostSalesCompactMoney('en', 'INR', 4850000), '₹48,500');
    expect(hostSalesCompactMoney('en', 'INR', 0), '₹0');
    expect(hostSalesCompactMoney('en', 'USD', 12500000), r'$125K');
  });

  group("the chart's bars divide by the currency's own minor unit", () {
    const month = HostSalesMonth(2026, 12);
    const summary = HostSalesSummary(
      month: month,
      paymentCount: 3,
      placeCount: 5,
      amountMinor: 300000,
      refundedMinor: 0,
      providerFeeMinor: 0,
    );

    Future<num> lastBar(WidgetTester tester, String currency) async {
      await pumpOrganizerBody(
        tester,
        HostSalesBody(
          state: HostSalesState(
            currencyCode: currency,
            month: month,
            currentMonth: month,
            filter: HostSalesFilter.all,
            summary: summary,
            history: [
              for (final item in month.trailing(6))
                item == month ? summary : emptyHostSales(item),
            ],
          ),
          onAction: (_) {},
          onOpenSale: (_) {},
        ),
      );
      final chart = tester.widget<CatchBarIndicator>(
        find.byKey(const ValueKey<String>('host-sales-chart')),
      );
      return chart.bars.last.value;
    }

    testWidgets('rupees and Nepali rupees are hundredths', (tester) async {
      expect(await lastBar(tester, 'INR'), 3000);
      expect(await lastBar(tester, 'NPR'), 3000);
    });

    testWidgets('the chart names its currency once it leaves another out', (
      tester,
    ) async {
      Future<void> pump({required bool leavesOut}) => pumpOrganizerBody(
        tester,
        HostSalesBody(
          state: HostSalesState(
            currencyCode: 'INR',
            month: month,
            currentMonth: month,
            filter: HostSalesFilter.all,
            summary: summary,
            history: const [summary],
            historyLeavesOut: leavesOut,
          ),
          onAction: (_) {},
          onOpenSale: (_) {},
        ),
      );
      await pump(leavesOut: false);
      expect(
        find.text('Paid by guests, before refunds and fees'),
        findsOneWidget,
      );
      await pump(leavesOut: true);
      expect(
        find.text('Paid by guests, before refunds and fees · INR'),
        findsOneWidget,
      );
    });

    testWidgets('yen have no minor unit', (tester) async {
      expect(await lastBar(tester, 'JPY'), 300000);
    });
  });
}
