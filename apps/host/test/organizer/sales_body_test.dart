import 'package:catch_host_app/organizer/sale_sheet.dart';
import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_test_support/empty_host_sales.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

const _december = HostSalesMonth(2026, 12);

HostSale _sale({
  String id = 'pp_1',
  String? guestName = 'Asha Verma',
  int amountMinor = 120000,
  int refundedMinor = 0,
  HostSaleStatus status = HostSaleStatus.paid,
}) => HostSale(
  paymentId: id,
  purpose: HostSalePurpose.publicEvent,
  capturedAt: DateTime(2026, 12, 3, 18, 30),
  currency: 'INR',
  amountMinor: amountMinor,
  refundedMinor: refundedMinor,
  providerFeeMinor: 2832,
  netMinor: amountMinor - refundedMinor - 2832,
  placeCount: 2,
  status: status,
  eventId: 'quiz-night',
  itemName: 'Quiz night',
  guestName: guestName,
  providerPaymentId: 'pay_test_1',
);

const _summary = HostSalesSummary(
  month: _december,
  paymentCount: 3,
  placeCount: 5,
  amountMinor: 300000,
  refundedMinor: 50000,
  providerFeeMinor: 7080,
);

HostSalesState _state({
  bool isOwner = true,
  HostSalesFilter filter = HostSalesFilter.all,
  HostSalesSummary? summary = _summary,
  HostSalesPage? page,
  HostSalesMonth month = _december,
  List<HostMembershipSales>? memberships,
}) => HostSalesState(
  memberships: memberships,
  isOwner: isOwner,
  currencyCode: 'INR',
  month: month,
  currentMonth: _december,
  filter: filter,
  summary: summary,
  history: [
    for (final item in month.trailing(6))
      item == month ? summary : emptyHostSales(item),
  ],
  page: page,
);

class _Calls {
  final actions = <HostSalesAction>[];
  final opened = <HostSale>[];
}

Future<_Calls> _pump(WidgetTester tester, HostSalesState state) async {
  final calls = _Calls();
  await pumpOrganizerBody(
    tester,
    HostSalesBody(
      state: state,
      onAction: calls.actions.add,
      onOpenSale: calls.opened.add,
    ),
  );
  return calls;
}

void main() {
  testWidgets('an owner sees the month net, how it is made up, the months '
      'before and who paid, with nothing about ${Brand.name} charges', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _state(
        page: HostSalesPage(
          sales: [
            _sale(),
            _sale(
              id: 'pp_2',
              guestName: null,
              amountMinor: 60000,
              refundedMinor: 60000,
              status: HostSaleStatus.refunded,
            ),
          ],
          hasMore: true,
        ),
      ),
    );

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Net to your account so far'), findsOneWidget);
    expect(find.text('₹2,429.20'), findsWidgets);
    expect(find.text('3 payments · 5 tickets'), findsOneWidget);
    expect(find.text('−₹500'), findsOneWidget);
    expect(find.text('−₹70.80'), findsOneWidget);
    expect(find.byKey(const ValueKey('host-sales-chart')), findsOneWidget);
    expect(find.text('Asha Verma'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Refunded'), findsOneWidget);
    expect(find.textContaining(Brand.name), findsNothing);

    await tester.tap(find.byKey(const ValueKey('host-sales-previous')));
    await tester.tap(find.byKey(const ValueKey('host-sales-more')));
    await tester.tap(find.byKey(const ValueKey('host-sale-pp_1')));
    expect(calls.actions, [
      HostSalesAction.previousMonth,
      HostSalesAction.showMore,
    ]);
    expect(calls.opened.single.paymentId, 'pp_1');
  });

  testWidgets('memberships stay apart from the net, each currency on its own', (
    tester,
  ) async {
    const month = HostSalesMonth(2026, 12);
    await _pump(
      tester,
      _state(
        page: const HostSalesPage(sales: [], hasMore: false),
        memberships: const [
          HostMembershipSales(
            month: month,
            currency: 'INR',
            paymentCount: 2,
            paidMinor: 99800,
            receivedMinor: 89820,
          ),
          HostMembershipSales(
            month: month,
            currency: 'NPR',
            paymentCount: 1,
            paidMinor: 100000,
            receivedMinor: 100000,
          ),
        ],
      ),
    );

    expect(find.text('MEMBERSHIPS'), findsOneWidget);
    expect(find.text('₹998'), findsOneWidget);
    expect(
      find.text('2 payments · before provider fees, not in the net above'),
      findsOneWidget,
    );
    // Only money we split shows what reached the organizer.
    expect(find.text('₹898.20'), findsOneWidget);
    expect(find.text('Sent to your account'), findsOneWidget);
    // The net is still the ticket sales alone.
    expect(find.text('₹2,429.20'), findsWidgets);
  });

  testWidgets('a month no member paid in has no Memberships heading', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(
        page: const HostSalesPage(sales: [], hasMore: false),
        memberships: const [],
      ),
    );
    expect(find.text('MEMBERSHIPS'), findsNothing);
  });

  testWidgets('the current month cannot step forward; a past month can', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _state(page: const HostSalesPage(sales: [], hasMore: false)),
    );
    await tester.tap(find.byKey(const ValueKey('host-sales-next')));
    expect(calls.actions, isEmpty);
    expect(find.text('No sales in December 2026.'), findsOneWidget);

    final past = await _pump(
      tester,
      _state(
        month: _december.previous,
        summary: emptyHostSales(const HostSalesMonth(2026, 11)),
        page: const HostSalesPage(sales: [], hasMore: false),
      ),
    );
    expect(find.text('Net to your account'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-sales-next')));
    expect(past.actions, [HostSalesAction.nextMonth]);
  });

  testWidgets('the refunds filter says when a month has none', (tester) async {
    final calls = await _pump(
      tester,
      _state(
        filter: HostSalesFilter.refunds,
        page: const HostSalesPage(sales: [], hasMore: false),
      ),
    );
    expect(find.text('No refunds in December 2026.'), findsOneWidget);
    await tester.tap(find.text('All'));
    expect(calls.actions, [HostSalesAction.showAll]);
  });

  testWidgets('a team member who is not the owner sees no money', (
    tester,
  ) async {
    await _pump(tester, _state(isOwner: false));
    expect(find.text('Net to your account so far'), findsNothing);
    expect(find.textContaining('₹'), findsNothing);
  });

  testWidgets('a payment opens with its amounts and provider id', (
    tester,
  ) async {
    await pumpOrganizerBody(
      tester,
      HostSaleSheet(
        sale: _sale(refundedMinor: 20000, status: HostSaleStatus.partRefunded),
        currencyCode: 'INR',
      ),
    );
    expect(find.text('Asha Verma'), findsOneWidget);
    expect(find.text('Part refunded'), findsOneWidget);
    expect(find.text('₹1,200'), findsOneWidget);
    expect(find.text('−₹200'), findsOneWidget);
    expect(find.text('−₹28.32'), findsOneWidget);
    expect(find.text('₹971.68'), findsOneWidget);
    expect(find.text('pay_test_1'), findsOneWidget);
    expect(find.text('Copy payment ID'), findsOneWidget);
  });
}
