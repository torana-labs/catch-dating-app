import 'package:catch_host_app/organizer/sale_screen.dart';
import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_host_app/organizer/widgets/sales_title_card.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_payments/domain/host_membership_sales.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_test_support/empty_host_sales.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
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
  String currency = 'INR',
  HostSalePurpose purpose = HostSalePurpose.publicEvent,
  int refundPendingMinor = 0,
}) => HostSale(
  refundPendingMinor: refundPendingMinor,
  paymentId: id,
  purpose: purpose,
  capturedAt: DateTime(2026, 12, 3, 18, 30),
  currency: currency,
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
  HostSalesFilter filter = HostSalesFilter.all,
  HostSalesSummary? summary = _summary,
  HostSalesPage? page,
  HostSalesMonth month = _december,
  List<HostMembershipSales>? memberships,
  List<HostSalesSummary> otherSales = const [],
}) => HostSalesState(
  otherSales: otherSales,
  memberships: memberships,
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
    title: 'Sales',
    titleCard: state.nothingYet
        ? null
        : HostSalesTitleCard(state: state, onAction: calls.actions.add),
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
    expect(find.text('To your Razorpay account so far'), findsOneWidget);
    expect(find.text('₹2,429.20'), findsWidgets);
    expect(find.text('3 payments, 5 tickets'), findsOneWidget);
    expect(find.text('−₹500'), findsOneWidget);
    expect(find.text('−₹70.80'), findsOneWidget);
    expect(find.byKey(const ValueKey('host-sales-chart')), findsOneWidget);
    expect(find.text('Asha Verma'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('3 Dec, 6:30 PM'), findsOneWidget);
    expect(find.text('3 Dec, 6:30 PM · Refunded'), findsOneWidget);
    expect(find.text('Razorpay fees'), findsOneWidget);
    expect(find.text('₹3K'), findsOneWidget);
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

    expect(find.text('Memberships'), findsOneWidget);
    expect(find.text('₹998'), findsOneWidget);
    expect(
      find.text('2 payments, before fees. Not in the total above.'),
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
    expect(find.text('Memberships'), findsNothing);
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
    expect(find.text('To your Razorpay account'), findsOneWidget);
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

  group('months with nothing sold', () {
    HostSalesState quiet({bool? hasSales, Object? error}) => HostSalesState(
      currencyCode: 'INR',
      month: _december,
      currentMonth: _december,
      filter: HostSalesFilter.all,
      summary: emptyHostSales(_december),
      history: [for (final item in _december.trailing(6)) emptyHostSales(item)],
      memberships: const [],
      page: const HostSalesPage(sales: [], hasMore: false),
      hasSales: hasSales,
      error: error,
    );

    testWidgets('only an organizer who never sold anything sees the notice', (
      tester,
    ) async {
      await _pump(tester, quiet(hasSales: false));
      expect(find.text('Nothing sold yet'), findsOneWidget);
      expect(find.byKey(const ValueKey('host-sales-month')), findsNothing);

      // A quiet half year keeps the way back to the months before it.
      for (final hasSales in [true, null]) {
        await _pump(tester, quiet(hasSales: hasSales));
        expect(find.text('Nothing sold yet'), findsNothing);
        expect(
          find.byKey(const ValueKey('host-sales-previous')),
          findsOneWidget,
        );
      }
    });
  });

  testWidgets('sales that cannot be read keep the month and offer a retry', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostSalesState(
        currencyCode: 'INR',
        month: _december,
        currentMonth: _december,
        filter: HostSalesFilter.all,
        history: List.filled(6, null),
        error: StateError('offline'),
      ),
    );
    expect(find.text('Your sales didn’t load'), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Payments'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(calls.actions, [HostSalesAction.retry]);
  });

  group('refunds to make', () {
    final ticket = OrganizerRefund(
      source: OrganizerRefundSource.publicEvent,
      paymentId: 'pp_${'1' * 32}',
      amountMinor: 150000,
      currency: 'INR',
      dueSince: organizerNow.subtract(const Duration(days: 3, hours: 2)),
      guestName: 'Asha Verma',
      itemName: 'Long Table Supper',
    );
    final offer = OrganizerRefund(
      source: OrganizerRefundSource.offer,
      paymentId: 'ep_${'2' * 32}',
      amountMinor: 4999,
      currency: 'USD',
      dueSince: organizerNow.subtract(const Duration(days: 1, hours: 1)),
    );
    final form = OrganizerRefund(
      source: OrganizerRefundSource.form,
      paymentId: 'fp_${'3' * 32}',
      amountMinor: 20000,
      currency: 'INR',
      dueSince: organizerNow.subtract(const Duration(hours: 5)),
    );

    Future<List<OrganizerRefund>> pumpRefunds(
      WidgetTester tester, {
      required List<OrganizerRefund>? refunds,
      Object? error,
      String? confirming,
      List<HostSalesAction>? actions,
      bool isOwner = true,
    }) async {
      final confirmed = <OrganizerRefund>[];
      await pumpOrganizerBody(
        tester,
        HostSalesBody(
          state: HostSalesState(
            currencyCode: 'INR',
            month: _december,
            currentMonth: _december,
            filter: HostSalesFilter.all,
            summary: _summary,
            history: [
              for (final item in _december.trailing(6)) emptyHostSales(item),
            ],
            page: const HostSalesPage(sales: [], hasMore: false),
            now: organizerNow,
            refunds: refunds,
            refundsError: error,
            confirmingRefundId: confirming,
            isOwner: isOwner,
            ownerName: 'Mira Shah',
          ),
          onAction: (action) => actions?.add(action),
          onOpenSale: (_) {},
          onConfirmRefund: confirmed.add,
        ),
      );
      return confirmed;
    }

    // The month's title card leads the page; its breakdown follows these.
    double breakdownTop(WidgetTester tester) =>
        tester.getTopLeft(find.text('Ticket sales')).dy;

    testWidgets('no refunds, or none read yet, show no section', (
      tester,
    ) async {
      await pumpRefunds(tester, refunds: const []);
      expect(find.byKey(const ValueKey('host-sales-refunds')), findsNothing);
      expect(find.text('Refunds to make'), findsNothing);

      await pumpRefunds(tester, refunds: null);
      expect(find.byKey(const ValueKey('host-sales-refunds')), findsNothing);
      expect(
        find.byKey(const ValueKey('host-sales-refunds-unreadable')),
        findsNothing,
      );
    });

    testWidgets('refunds that cannot be read say so, above the breakdown, '
        'and offer a retry', (tester) async {
      final actions = <HostSalesAction>[];
      await pumpRefunds(
        tester,
        refunds: null,
        error: StateError('offline'),
        actions: actions,
      );

      final notice = find.byKey(
        const ValueKey('host-sales-refunds-unreadable'),
      );
      expect(notice, findsOneWidget);
      expect(
        find.text('We couldn’t load the refunds you owe guests.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('host-sales-refunds')), findsNothing);
      expect(tester.getTopLeft(notice).dy, lessThan(breakdownTop(tester)));
      await tester.tap(
        find.descendant(of: notice, matching: find.text('Try again')),
      );
      expect(actions, [HostSalesAction.retryRefunds]);
    });

    testWidgets('each row shows its own currency, what it was for and how '
        'long it has waited, above the breakdown', (tester) async {
      await pumpRefunds(tester, refunds: [ticket, offer, form]);

      expect(find.text('Refunds to make'), findsOneWidget);
      expect(find.text('₹1,500'), findsOneWidget);
      expect(find.text(r'$49.99'), findsOneWidget);
      expect(find.text('₹200'), findsOneWidget);
      expect(find.text('Asha Verma · Long Table Supper'), findsOneWidget);
      expect(find.text('Offer'), findsOneWidget);
      expect(find.text('Form fee'), findsOneWidget);
      expect(find.text('Due for 3 days'), findsOneWidget);
      expect(find.text('Due for 1 day'), findsOneWidget);
      expect(find.text('Due today'), findsOneWidget);
      expect(
        find.text(
          'Your payment service can’t send these for you. Refund each guest '
          'there, then mark it done.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(CatchButton, 'Mark done'), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('host-sales-refunds'))).dy,
        lessThan(breakdownTop(tester)),
      );
    });

    testWidgets('a host who sees sales reads the rows and who makes them, '
        'with nothing to press', (tester) async {
      await pumpRefunds(tester, refunds: [ticket], isOwner: false);
      expect(find.text('Asha Verma · Long Table Supper'), findsOneWidget);
      expect(
        find.text('Mira Shah makes these, then marks each one done.'),
        findsOneWidget,
      );
      expect(find.text('Mark done'), findsNothing);
    });

    testWidgets('Mark done asks first, and only a confirm records it', (
      tester,
    ) async {
      final confirmed = await pumpRefunds(tester, refunds: [ticket, offer]);

      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('host-sales-refund-${offer.paymentId}')),
          matching: find.text('Mark done'),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text(r'Mark $49.99 refunded?'), findsOneWidget);
      expect(
        find.text(
          'Do this only after you’ve refunded the guest in your own payment '
          'dashboard. Once you confirm, the guest sees the refund.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await pumpFeatureUi(tester);
      expect(confirmed, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('host-sales-refund-${offer.paymentId}')),
          matching: find.text('Mark done'),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(CatchDialog<bool>),
          matching: find.text('Mark done'),
        ),
      );
      await pumpFeatureUi(tester);
      expect(confirmed, [offer]);
    });

    testWidgets('a running confirm holds the buttons; a failed one says so', (
      tester,
    ) async {
      final confirmed = await pumpRefunds(
        tester,
        refunds: [ticket],
        confirming: ticket.paymentId,
        error: StateError('offline'),
      );
      await tester.tap(find.widgetWithText(CatchButton, 'Mark done'));
      await pumpFeatureUi(tester);
      expect(find.text(r'Mark ₹1,500 refunded?'), findsNothing);
      expect(confirmed, isEmpty);
      expect(
        find.text('We couldn’t mark that refund. Try again.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a payment opens with its amounts and provider id', (
    tester,
  ) async {
    await pumpOrganizerPage(
      tester,
      HostSaleScreen(
        sale: _sale(refundedMinor: 20000, status: HostSaleStatus.partRefunded),
      ),
    );
    expect(find.text('Asha Verma'), findsOneWidget);
    expect(find.text('Part refunded'), findsOneWidget);
    expect(find.text('₹1,200'), findsOneWidget);
    expect(find.text('−₹200'), findsOneWidget);
    expect(find.text('−₹28.32'), findsOneWidget);
    expect(find.text('₹971.68'), findsOneWidget);
    expect(find.text('pay_test_1'), findsOneWidget);
    expect(find.byKey(const ValueKey('host-sale-copy-id')), findsOneWidget);
  });

  testWidgets('sales in a second currency have their own lines and net', (
    tester,
  ) async {
    await pumpOrganizerPage(
      tester,
      HostSalesBody(
        state: _state(
          page: const HostSalesPage(sales: [], hasMore: false),
          otherSales: const [
            HostSalesSummary(
              month: _december,
              currency: 'USD',
              paymentCount: 1,
              placeCount: 1,
              amountMinor: 4000,
              refundedMinor: 0,
              providerFeeMinor: 100,
            ),
          ],
        ),
        onAction: (_) {},
        onOpenSale: (_) {},
      ),
    );
    expect(find.text('₹3,000'), findsOneWidget);
    final other = find.byKey(const ValueKey('host-sales-breakdown-USD'));
    for (final text in [r'$40', r'−$1', r'$39']) {
      expect(
        find.descendant(of: other, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
  });

  testWidgets('a refund still owed to the guest says so', (tester) async {
    await pumpOrganizerPage(
      tester,
      HostSaleScreen(sale: _sale(refundPendingMinor: 120000)),
    );
    expect(find.text('Refund pending'), findsOneWidget);
  });

  testWidgets('a form fee is not a ticket', (tester) async {
    await pumpOrganizerPage(
      tester,
      HostSaleScreen(sale: _sale(purpose: HostSalePurpose.form)),
    );
    expect(find.text('Quiz night'), findsOneWidget);
    expect(find.textContaining('ticket'), findsNothing);
  });

  testWidgets('a sale keeps the currency it was paid in', (tester) async {
    await pumpOrganizerPage(
      tester,
      HostSaleScreen(sale: _sale(currency: 'NPR')),
    );
    expect(find.textContaining('₹'), findsNothing);
    expect(find.textContaining('1,200'), findsOneWidget);
  });
}
