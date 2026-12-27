import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_body.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/empty_host_sales.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

final _l10n = AppLocalizationsEn();

class _Calls {
  final actions = <OrganizerPaymentsAction>[];
  final connections = <(CatalogPaymentProvider, HostPaymentConnectionAction)>[];
}

Future<_Calls> _pump(
  WidgetTester tester,
  OrganizerPaymentsState state, {
  Widget Function(OrganizerKeyPaymentProvider provider)? keyConnection,
}) async {
  final calls = _Calls();
  await pumpOrganizerBody(
    tester,
    OrganizerPaymentsBody(
      state: state,
      onAction: calls.actions.add,
      onConnection: (provider, action) =>
          calls.connections.add((provider, action)),
      keyConnection: keyConnection,
    ),
  );
  return calls;
}

/// An owner's Payments and billing in the market that prices in [currency].
OrganizerPaymentsState _market(String currency, {bool connected = true}) =>
    OrganizerPaymentsState(
      isOwner: true,
      currencyCode: currency,
      now: organizerNow,
      setup: razorpaySetup(connected: connected),
      bills: const [],
    );

/// A market whose providers the app cannot connect, as Nepal was before
/// Khalti.
class _NoProviderState extends OrganizerPaymentsState {
  const _NoProviderState(DateTime now)
    : super(isOwner: true, currencyCode: 'NPR', now: now, bills: const []);

  @override
  List<CatalogPaymentProvider> get providers => const [];
}

Finder _card(CatalogPaymentProvider provider) =>
    find.byKey(ValueKey('payments-${provider.name}-card'));

void main() {
  testWidgets('an owner sees Razorpay, the bill status, the plan, the bills '
      'and set-up, with no Catch price and no way to pay or buy', (
    tester,
  ) async {
    final current = organizerBill();
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(),
        bills: [
          current,
          organizerBill(
            id: 'bill-sep',
            month: DateTime(2026, 9),
            status: HostOrganizerBillStatus.paid,
            commissionMinor: 1000000,
            capped: true,
          ),
          organizerBill(
            id: 'bill-aug',
            month: DateTime(2026, 8),
            status: HostOrganizerBillStatus.free,
            commissionMinor: 0,
          ),
        ],
      ),
    );

    expect(find.text('Razorpay account'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Guests pay you'), lessThan(top('Razorpay account')));
    expect(
      top('Razorpay account'),
      lessThan(top('What you pay ${Brand.name}')),
    );
    expect(top('What you pay ${Brand.name}'), lessThan(top('Your plan')));
    expect(find.text('Your ${Brand.name} bill · October 2026'), findsOneWidget);
    expect(find.text('Due November 15'), findsOneWidget);
    expect(
      find.textContaining('${Brand.name} emailed you this bill.'),
      findsOneWidget,
    );
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.text('Ticketing plan'), findsOneWidget);
    expect(find.text('Due'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Free trial'), findsOneWidget);
    // App Store guideline 3.1.3(f): no Catch price, cap, Pay or plan link.
    expect(find.text('₹7,400'), findsNothing);
    expect(find.textContaining('cap.'), findsNothing);
    expect(find.text('Compare plans'), findsNothing);
    expect(find.byKey(const ValueKey('payments-pay-bill')), findsNothing);
    expect(find.byKey(const ValueKey('payments-compare-plans')), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('payments-razorpay-disconnect')),
    );
    await tester.tap(find.text('Refunds'));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.disconnect),
    ]);
    expect(calls.actions, [OrganizerPaymentsAction.refunds]);
  });

  testWidgets('a refund credit is status text on the bill, never an amount', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(),
        bills: [
          organizerBill(refundCreditAppliedMinor: 2500),
          organizerBill(
            id: 'bill-sep',
            month: DateTime(2026, 9),
            status: HostOrganizerBillStatus.free,
            commissionMinor: 0,
            refundCreditAppliedMinor: 5000,
            refundCreditCarriedMinor: 45000,
          ),
        ],
      ),
    );

    expect(find.textContaining('includes a refund credit'), findsOneWidget);
    expect(find.text('Covered by a refund credit'), findsOneWidget);
    expect(find.text('Free trial'), findsNothing);
    // App Store guideline 3.1.3(f): no Catch amount for the credit.
    expect(find.textContaining('₹25'), findsNothing);
    expect(find.textContaining('₹450'), findsNothing);
  });

  testWidgets('the plan shows tools-only as status, never its price', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(),
        bills: const [],
        plan: HostPlanStatus(
          kind: HostPlanKind.toolsOnly,
          state: HostPlanState.active,
          startsAt: DateTime(2026, 10),
          endsAt: DateTime(2027, 1, 8),
        ),
      ),
    );
    expect(find.text('Tools-only plan until Jan 8, 2027'), findsOneWidget);
    expect(find.text('No bills yet'), findsOneWidget);
  });

  testWidgets('without a connection the tile offers Connect Razorpay', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(connected: false),
        bills: const [],
      ),
    );

    expect(find.text('Not connected'), findsWidgets);
    expect(find.text('No bills yet'), findsOneWidget);
    expect(
      find.text(
        '${Brand.name} bills you when a billing cycle ends, for sales after '
        'your free trial and any WhatsApp messages we send for you.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'No Razorpay account yet? Create one at razorpay.com and finish '
        'Razorpay’s verification, then connect it here.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('payments-razorpay-connect')));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.connect),
    ]);
  });

  for (final error in [null, StateError('offline')]) {
    testWidgets('an account ${error == null ? 'being' : 'that could not be'} '
        'read is never called not connected', (tester) async {
      await _pump(
        tester,
        OrganizerPaymentsState(
          isOwner: true,
          currencyCode: 'INR',
          now: organizerNow,
          connectionError: error,
          bills: const [],
        ),
      );

      expect(find.text('Not connected'), findsNothing);
    });
  }

  testWidgets('a broken connection offers Reconnect', (tester) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(ready: false),
        bills: const [],
      ),
    );

    expect(find.text('Needs reconnecting'), findsOneWidget);
    expect(find.text('Not connected'), findsNothing);
    expect(find.textContaining('new paid bookings'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payments-razorpay-reconnect')));
    await tester.tap(
      find.byKey(const ValueKey('payments-razorpay-disconnect')),
    );
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.reconnect),
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.disconnect),
    ]);
  });

  testWidgets('an unfinished connection says how to finish or drop it', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(
          status: HostFormPaymentConnectionStatus.connecting,
        ),
        bills: const [],
      ),
    );

    expect(find.text('Connecting'), findsOneWidget);
    expect(find.textContaining('Didn’t finish approving'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('payments-razorpay-disconnect')),
      findsOneWidget,
    );
  });

  testWidgets('an account in test mode says no real money moves', (
    tester,
  ) async {
    OrganizerPaymentsState state(HostFormPaymentMode mode) =>
        OrganizerPaymentsState(
          isOwner: true,
          currencyCode: 'INR',
          now: organizerNow,
          setup: razorpaySetup(mode: mode),
          bills: const [],
        );
    await _pump(tester, state(HostFormPaymentMode.live));
    expect(find.text(_l10n.hostFormPaymentTest), findsNothing);
    await _pump(tester, state(HostFormPaymentMode.test));
    expect(find.text(_l10n.hostFormPaymentTest), findsOneWidget);
  });

  testWidgets('an Indian organizer sees one Razorpay card and no other', (
    tester,
  ) async {
    await _pump(
      tester,
      _market('INR'),
      keyConnection: (_) => fail('India has no key-based provider'),
    );

    for (final provider in CatalogPaymentProvider.values) {
      expect(
        _card(provider),
        provider == CatalogPaymentProvider.razorpay
            ? findsOneWidget
            : findsNothing,
      );
    }
    expect(
      find.text(
        _l10n.hostPaymentConnectionAccountTitle(
          providerLabel: CatalogPaymentProvider.razorpay.label,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a Nepal organizer sees only the provider the app can connect', (
    tester,
  ) async {
    final built = <OrganizerKeyPaymentProvider>[];
    await _pump(
      tester,
      _market('NPR', connected: false),
      keyConnection: (provider) {
        built.add(provider);
        return SizedBox(key: ValueKey('key-${provider.name}'), height: 1);
      },
    );

    // Khalti connects by key, in its own card.
    expect(built, [OrganizerKeyPaymentProvider.khalti]);
    // eSewa has no connection path yet, so nothing offers it.
    expect(
      find.textContaining(CatalogPaymentProvider.esewa.label),
      findsNothing,
    );
    expect(_card(CatalogPaymentProvider.razorpay), findsNothing);
    final transfer = find.byKey(const ValueKey('payments-row-transfer'));
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('key-khalti'))).dy,
      lessThan(tester.getTopLeft(transfer).dy),
    );
    expect(find.byKey(const ValueKey('payments-row-refunds')), findsOneWidget);
  });

  testWidgets('with no provider to connect, the payment QR comes first', (
    tester,
  ) async {
    await _pump(tester, _NoProviderState(organizerNow));
    final transfer = find.byKey(const ValueKey('payments-row-transfer'));
    expect(transfer, findsOneWidget);
    expect(
      tester.getTopLeft(transfer).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('payments-sales'))).dy,
      ),
    );
  });

  group('this month’s sales', () {
    HostSalesSummary sales({int payments = 0, int refunded = 0}) =>
        HostSalesSummary(
          month: HostSalesMonth.of(organizerNow),
          paymentCount: payments,
          placeCount: payments,
          amountMinor: payments * 50000,
          refundedMinor: refunded,
          providerFeeMinor: 0,
        );
    OrganizerPaymentsState state({
      HostSalesSummary? sales,
      bool failed = false,
    }) => OrganizerPaymentsState(
      isOwner: true,
      currencyCode: 'INR',
      now: organizerNow,
      setup: razorpaySetup(),
      bills: const [],
      sales: sales,
      salesFailed: failed,
    );
    final net = find.byKey(const ValueKey('payments-sales-net'));
    final none = find.byKey(const ValueKey('payments-sales-none'));
    final failed = find.byKey(const ValueKey('payments-sales-unreadable'));
    final loading = find.descendant(
      of: find.byKey(const ValueKey('payments-sales')),
      matching: find.byType(CatchSkeleton),
    );

    testWidgets('shows the amount, or says there are none', (tester) async {
      await _pump(tester, state(sales: sales(payments: 3)));
      expect(find.text('₹1,500'), findsOneWidget);
      expect(none, findsNothing);

      await _pump(tester, state(sales: sales()));
      expect(find.text('No sales yet'), findsOneWidget);
      expect(net, findsNothing);
      expect(loading, findsNothing);

      // A refund of an earlier month's sale is still money that moved.
      await _pump(tester, state(sales: sales(refunded: 50000)));
      expect(net, findsOneWidget);
      expect(none, findsNothing);
    });

    testWidgets('loads only while it loads, and a failed read tries again', (
      tester,
    ) async {
      await _pump(tester, state());
      expect(loading, findsOneWidget);
      expect(none, findsNothing);

      final calls = await _pump(tester, state(failed: true));
      expect(loading, findsNothing);
      expect(net, findsNothing);
      await tester.tap(
        find.descendant(of: failed, matching: find.text('Try again')),
      );
      expect(calls.actions, [OrganizerPaymentsAction.retrySales]);
    });
  });

  testWidgets('only a bill to pay stands out', (tester) async {
    CatchSurface card() =>
        tester.widget(find.byKey(const ValueKey('payments-bill')));
    Future<void> show(List<HostOrganizerBill>? bills) => _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(),
        bills: bills,
      ),
    );
    for (final due in [DateTime(2026, 11, 15), DateTime(2026, 11, 2)]) {
      await show([organizerBill(dueAt: due)]);
      expect(card().block, CatchSurfaceBlock.spotlight, reason: '$due');
    }
    for (final status in HostOrganizerBillStatus.values) {
      if (status == HostOrganizerBillStatus.sent) continue;
      await show([organizerBill(status: status)]);
      expect(card().block, CatchSurfaceBlock.tile, reason: status.name);
    }
    await show(null);
    expect(card().block, CatchSurfaceBlock.tile);
    await show(const []);
    expect(card().block, CatchSurfaceBlock.tile);
    expect(find.textContaining('No bills yet'), findsOneWidget);
  });

  group('a US organizer sees their Stripe account as Stripe reports it', () {
    const stripe = CatalogPaymentProvider.stripe;
    OrganizerPaymentsState us(
      HostPaymentConnectionState? onboarded, {
      bool pending = false,
      Object? error,
    }) => OrganizerPaymentsState(
      isOwner: true,
      currencyCode: 'USD',
      now: organizerNow,
      onboarded: onboarded,
      onboardedPending: pending,
      onboardedError: error,
      bills: const [],
    );
    Finder button(String name) => find.byKey(ValueKey('payments-stripe-$name'));

    testWidgets('not connected: Connect opens onboarding', (tester) async {
      final calls = await _pump(
        tester,
        us(HostPaymentConnectionState.notConnected),
      );

      expect(_card(stripe), findsOneWidget);
      expect(_card(CatalogPaymentProvider.razorpay), findsNothing);
      expect(
        find.text(
          _l10n.hostPaymentConnectionAccountTitle(providerLabel: stripe.label),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card(stripe),
          matching: find.text(_l10n.hostOrganizerPaymentAccountNotConnected),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          _l10n.hostPaymentConnectionNotInApp(providerLabel: stripe.label),
        ),
        findsNothing,
      );
      expect(
        find.text(_l10n.hostKeyConnectionConnect(provider: stripe.label)),
        findsOneWidget,
      );
      expect(button('refresh'), findsNothing);
      expect(find.byKey(const ValueKey('payments-row-stripe')), findsNothing);

      await tester.tap(button('connect'));
      expect(calls.connections, [
        (stripe, HostPaymentConnectionAction.connect),
      ]);
    });

    testWidgets('connecting: resume onboarding or check again', (tester) async {
      final calls = await _pump(
        tester,
        us(HostPaymentConnectionState.connecting),
      );

      expect(
        find.descendant(
          of: _card(stripe),
          matching: find.text(_l10n.hostOrganizerPaymentAccountConnecting),
        ),
        findsOneWidget,
      );
      await tester.tap(button('connect'));
      await tester.tap(button('refresh'));
      expect(calls.connections, [
        (stripe, HostPaymentConnectionAction.reconnect),
        (stripe, HostPaymentConnectionAction.refresh),
      ]);
    });

    testWidgets('needs attention reads as needs reconnecting', (tester) async {
      await _pump(tester, us(HostPaymentConnectionState.needsReconnect));
      expect(
        find.descendant(
          of: _card(stripe),
          matching: find.text(_l10n.hostOrganizerPaymentAccountNeedsReconnect),
        ),
        findsOneWidget,
      );
      expect(button('connect'), findsOneWidget);
    });

    testWidgets('ready: connected, with only Check again', (tester) async {
      final calls = await _pump(tester, us(HostPaymentConnectionState.ready));

      expect(
        find.descendant(
          of: _card(stripe),
          matching: find.text(_l10n.hostOrganizerPaymentAccountConnected),
        ),
        findsOneWidget,
      );
      expect(button('connect'), findsNothing);
      await tester.tap(button('refresh'));
      expect(calls.connections, [
        (stripe, HostPaymentConnectionAction.refresh),
      ]);
    });

    testWidgets('a running command disables both commands', (tester) async {
      await _pump(
        tester,
        us(HostPaymentConnectionState.connecting, pending: true),
      );
      for (final name in ['connect', 'refresh']) {
        expect(
          tester.widget<CatchButton>(button(name)).onPressed,
          isNull,
          reason: name,
        );
      }
    });

    testWidgets('a failed command keeps the state and says so', (tester) async {
      await _pump(
        tester,
        us(HostPaymentConnectionState.ready, error: StateError('offline')),
      );
      expect(_card(stripe), findsOneWidget);
      expect(
        find.descendant(
          of: _card(stripe),
          matching: find.text(_l10n.hostPageProofFailed),
        ),
        findsOneWidget,
      );
    });

    testWidgets('an unreadable account offers Try again, not a state', (
      tester,
    ) async {
      final calls = await _pump(tester, us(null, error: StateError('offline')));
      expect(_card(stripe), findsNothing);
      expect(
        find.text(_l10n.hostOrganizerPaymentAccountNotConnected),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('payments-stripe-unreadable')),
        findsOneWidget,
      );
      await tester.tap(find.text(_l10n.hostOrganizerRetry));
      expect(calls.connections, [(stripe, HostPaymentConnectionAction.retry)]);
    });
  });

  testWidgets('the other ways guests can pay follow the country', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(),
        bills: const [],
        collectionMethods: const OrganizerCollectionMethods(
          localTransfer: LocalTransferMethod(
            enabled: true,
            rail: 'upi',
            payee: 'lanternlane@okbank',
          ),
        ),
      ),
    );
    expect(find.text('UPI'), findsOneWidget);
    expect(find.text('lanternlane@okbank'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    await tester.tap(find.text('UPI'));
    expect(calls.actions, [OrganizerPaymentsAction.guestMethods]);

    // Not read yet: the row suggests the method and says nothing about it.
    await _pump(tester, _market('NPR'));
    expect(find.text('Bank or wallet QR'), findsOneWidget);
    expect(find.text('UPI'), findsNothing);
    expect(find.text('Off'), findsNothing);

    await _pump(tester, _market('USD'));
    expect(find.byKey(const ValueKey('payments-row-transfer')), findsNothing);
    expect(find.byKey(const ValueKey('payments-row-link')), findsOneWidget);
  });

  testWidgets('every connection command carries its provider', (tester) async {
    final calls = await _pump(tester, _market('INR'));

    await tester.tap(find.byKey(const ValueKey('payments-razorpay-refresh')));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.refresh),
    ]);
    expect(calls.actions, isEmpty);
  });

  test('connect paths follow the catalog, one per provider', () {
    expect(
      {
        for (final provider in CatalogPaymentProvider.values)
          provider: hostPaymentConnectPath(provider),
      },
      {
        CatalogPaymentProvider.razorpay: HostPaymentConnectPath.signIn,
        CatalogPaymentProvider.stripe: HostPaymentConnectPath.onboarding,
        CatalogPaymentProvider.khalti: HostPaymentConnectPath.secretKey,
        CatalogPaymentProvider.esewa: HostPaymentConnectPath.none,
      },
    );
    final india = _market('INR');
    expect(india.providers, [CatalogPaymentProvider.razorpay]);
    expect(
      india.connectionOf(CatalogPaymentProvider.razorpay),
      HostPaymentConnectionState.ready,
    );
    final nepal = _market('NPR');
    expect(nepal.providers, [CatalogPaymentProvider.khalti]);
    // A key-based card reads its own connection.
    expect(nepal.connectionOf(CatalogPaymentProvider.khalti), isNull);
    expect(_market('USD').providers, [CatalogPaymentProvider.stripe]);
    // An onboarded account is null until read.
    expect(_market('USD').connectionOf(CatalogPaymentProvider.stripe), isNull);
    expect(
      hostOnboardedPaymentProvider(CatalogPaymentProvider.stripe),
      HostPaymentProvider.stripe,
    );
    expect(
      hostOnboardedPaymentProvider(CatalogPaymentProvider.razorpay),
      isNull,
    );
    expect(
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
      ).connectionOf(CatalogPaymentProvider.razorpay),
      isNull,
    );
  });

  group('refunds to make', () {
    final ticket = OrganizerRefund(
      source: OrganizerRefundSource.publicEvent,
      paymentId: 'pp_${'1' * 32}',
      amountMinor: 150000,
      currency: 'INR',
      dueSince: organizerNow.subtract(const Duration(days: 3, hours: 2)),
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
      bool isOwner = true,
      Object? error,
      String? confirming,
      List<OrganizerPaymentsAction>? actions,
    }) async {
      final confirmed = <OrganizerRefund>[];
      await pumpOrganizerBody(
        tester,
        OrganizerPaymentsBody(
          state: OrganizerPaymentsState(
            isOwner: isOwner,
            currencyCode: 'INR',
            now: organizerNow,
            setup: razorpaySetup(),
            bills: const [],
            // Read sales keep the skeleton still, so dialogs settle.
            sales: emptyHostSales(HostSalesMonth.of(organizerNow)),
            refunds: refunds,
            refundsError: error,
            confirmingRefundId: confirming,
          ),
          onAction: (action) => actions?.add(action),
          onConnection: (_, _) {},
          onConfirmRefund: confirmed.add,
        ),
      );
      return confirmed;
    }

    testWidgets('no refunds, or none read yet, show no section', (
      tester,
    ) async {
      await pumpRefunds(tester, refunds: const []);
      expect(find.byKey(const ValueKey('payments-refunds')), findsNothing);
      expect(find.text('Refunds to make'), findsNothing);

      await pumpRefunds(tester, refunds: null);
      expect(find.byKey(const ValueKey('payments-refunds')), findsNothing);
      expect(
        find.byKey(const ValueKey('payments-refunds-unreadable')),
        findsNothing,
      );
    });

    testWidgets('refunds that cannot be read say so, above the sales tile, '
        'and offer a retry', (tester) async {
      final actions = <OrganizerPaymentsAction>[];
      await pumpRefunds(
        tester,
        refunds: null,
        error: StateError('offline'),
        actions: actions,
      );

      final notice = find.byKey(const ValueKey('payments-refunds-unreadable'));
      expect(notice, findsOneWidget);
      expect(
        find.text('We couldn’t load the refunds you owe guests.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('payments-refunds')), findsNothing);
      expect(
        tester.getTopLeft(notice).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('payments-sales'))).dy,
        ),
      );
      await tester.tap(
        find.descendant(of: notice, matching: find.text('Try again')),
      );
      expect(actions, [OrganizerPaymentsAction.retryRefunds]);
    });

    testWidgets('a host who is not the owner never sees them', (tester) async {
      await pumpRefunds(tester, refunds: [ticket], isOwner: false);
      expect(find.byKey(const ValueKey('payments-refunds')), findsNothing);
    });

    testWidgets('each row shows its own currency, what it was for and how '
        'long it has waited, above the sales tile', (tester) async {
      await pumpRefunds(tester, refunds: [ticket, offer, form]);

      expect(find.text('Refunds to make'), findsOneWidget);
      expect(find.text('₹1,500'), findsOneWidget);
      expect(find.text(r'$49.99'), findsOneWidget);
      expect(find.text('₹200'), findsOneWidget);
      expect(find.text('Event ticket'), findsOneWidget);
      expect(find.text('Offer'), findsOneWidget);
      expect(find.text('Form fee'), findsOneWidget);
      expect(find.text('Due for 3 days'), findsOneWidget);
      expect(find.text('Due for 1 day'), findsOneWidget);
      expect(find.text('Due today'), findsOneWidget);
      expect(
        find.text(
          'Refund these guests in your own payment dashboard, then mark '
          'each one refunded.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(CatchButton, 'Refunded'), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('payments-refunds'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('payments-sales'))).dy,
        ),
      );
    });

    testWidgets('Mark refunded asks first, and only a confirm records it', (
      tester,
    ) async {
      final confirmed = await pumpRefunds(tester, refunds: [ticket, offer]);

      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('payments-refund-${offer.paymentId}')),
          matching: find.text('Refunded'),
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
          of: find.byKey(ValueKey('payments-refund-${offer.paymentId}')),
          matching: find.text('Refunded'),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(CatchDialog<bool>),
          matching: find.text('Mark refunded'),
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
      await tester.tap(find.widgetWithText(CatchButton, 'Refunded'));
      await pumpFeatureUi(tester);
      expect(find.text(r'Mark ₹1,500 refunded?'), findsNothing);
      expect(confirmed, isEmpty);
      expect(
        find.text('We couldn’t mark that refund. Try again.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('failed bills offer a retry', (tester) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(),
        billsError: StateError('offline'),
      ),
    );

    expect(find.text('We couldn’t load your bills.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(calls.actions, [OrganizerPaymentsAction.retryBills]);
  });

  testWidgets('a host who is not the owner sees why there is no money', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: false,
        currencyCode: 'INR',
        now: organizerNow,
      ),
    );

    expect(find.text('Only the owner sees money'), findsOneWidget);
    expect(find.text('Guests pay you directly'), findsNothing);
  });

  group('trial status', () {
    OrganizerPaymentsState withTrial(HostTrialStatus? trial) =>
        OrganizerPaymentsState(
          isOwner: true,
          currencyCode: 'INR',
          now: organizerNow,
          setup: razorpaySetup(),
          bills: const [],
          trial: trial,
        );

    testWidgets('a running trial shows days left and its end, no price', (
      tester,
    ) async {
      await _pump(
        tester,
        withTrial(
          HostTrialStatus(
            state: HostTrialState.active,
            startsAt: DateTime(2026, 10, 20),
            endsAt: DateTime(2026, 11, 19),
            daysLeft: 12,
          ),
        ),
      );
      expect(find.text('Free trial · 12 days left'), findsOneWidget);
      expect(
        find.text('Your free trial ends on Nov 19, 2026.'),
        findsOneWidget,
      );
    });

    testWidgets('an ended trial is neutral status with its date', (
      tester,
    ) async {
      await _pump(
        tester,
        withTrial(
          HostTrialStatus(
            state: HostTrialState.ended,
            startsAt: DateTime(2026, 9),
            endsAt: DateTime(2026, 10),
            daysLeft: null,
          ),
        ),
      );
      expect(find.text('Trial ended on Oct 1, 2026'), findsOneWidget);
    });

    testWidgets('before the first event the trial waits for it', (
      tester,
    ) async {
      await _pump(
        tester,
        withTrial(
          const HostTrialStatus(
            state: HostTrialState.notStarted,
            startsAt: null,
            endsAt: null,
            daysLeft: null,
          ),
        ),
      );
      expect(
        find.text('Free trial starts with your first event'),
        findsOneWidget,
      );
    });

    testWidgets('unknown terms or no status show nothing', (tester) async {
      await _pump(
        tester,
        withTrial(
          const HostTrialStatus(
            state: HostTrialState.unconfigured,
            startsAt: null,
            endsAt: null,
            daysLeft: null,
          ),
        ),
      );
      expect(find.byKey(const ValueKey('payments-trial-status')), findsNothing);
      await _pump(tester, withTrial(null));
      expect(find.byKey(const ValueKey('payments-trial-status')), findsNothing);
    });
  });

  testWidgets('revoked Razorpay access says so and offers Reconnect', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: 'INR',
        now: organizerNow,
        setup: razorpaySetup(
          ready: false,
          lastErrorCode: 'authorizationRevoked',
        ),
        bills: const [],
      ),
    );
    expect(find.text('Needs reconnecting'), findsWidgets);
    expect(
      find.textContaining(
        "${Brand.name}'s access to your Razorpay account was removed",
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('payments-razorpay-reconnect')));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.reconnect),
    ]);
  });

  group("the bill's sales divide by the currency's own minor unit", () {
    Future<void> pumpBill(WidgetTester tester, String currency) => _pump(
      tester,
      OrganizerPaymentsState(
        isOwner: true,
        currencyCode: currency,
        now: organizerNow,
        setup: razorpaySetup(),
        bills: [organizerBill()],
      ),
    );

    testWidgets('rupees in English still group the Indian way', (tester) async {
      await pumpBill(tester, 'INR');
      expect(
        find.textContaining('On ₹1,48,000 in sales and memberships'),
        findsOne,
      );
    });

    testWidgets('dollars are hundredths', (tester) async {
      await pumpBill(tester, 'USD');
      expect(
        find.textContaining('On \$148,000 in sales and memberships'),
        findsOne,
      );
    });

    testWidgets('yen have no minor unit', (tester) async {
      await pumpBill(tester, 'JPY');
      expect(
        find.textContaining('On ¥14,800,000 in sales and memberships'),
        findsOne,
      );
    });
  });
}
