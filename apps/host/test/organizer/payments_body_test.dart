import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_body.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_payments/domain/host_payment_account.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

final _l10n = AppLocalizationsEn();

class _Calls {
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
      details: const CatchSection(
        title: 'Your payment details',
        children: [CatchText('details')],
      ),
      onConnection: (provider, action) =>
          calls.connections.add((provider, action)),
      keyConnection: keyConnection,
    ),
  );
  return calls;
}

/// Getting paid in the market that prices in [currency].
OrganizerPaymentsState _market(
  String currency, {
  bool connected = true,
  HostFormPaymentConnectionAction? running,
}) => OrganizerPaymentsState(
  currencyCode: currency,
  setup: razorpaySetup(connected: connected),
  connectionRunning: running,
);

/// A market whose providers the app cannot connect, as Nepal was before
/// Khalti.
class _NoProviderState extends OrganizerPaymentsState {
  const _NoProviderState() : super(currencyCode: 'NPR');

  @override
  List<CatalogPaymentProvider> get providers => const [];
}

Finder _card(CatalogPaymentProvider provider) =>
    find.byKey(ValueKey('payments-${provider.name}-card'));

void main() {
  testWidgets('shows the account guests pay into, then the organizer’s own '
      'payment details, and nothing about ${Brand.name} bills', (tester) async {
    final calls = await _pump(tester, _market('INR'));

    expect(find.text('Razorpay account'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Razorpay account'), lessThan(top('Your payment details')));
    // The bill, sales and refunds have their own screens.
    expect(find.text('Your plan'), findsNothing);
    expect(find.textContaining('bill'), findsNothing);
    expect(find.text('Refunds'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('payments-razorpay-disconnect')),
    );
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.disconnect),
    ]);
  });

  testWidgets('a host who may change payments can’t disconnect, and reads '
      'who can', (tester) async {
    await _pump(
      tester,
      OrganizerPaymentsState(
        currencyCode: 'INR',
        canDisconnect: false,
        ownerName: 'Meher',
        setup: razorpaySetup(),
      ),
    );
    expect(
      find.byKey(const ValueKey('payments-razorpay-disconnect')),
      findsNothing,
    );
    expect(find.text('Only Meher can disconnect it.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('payments-razorpay-refresh')),
      findsOneWidget,
    );
  });

  testWidgets('with no provider to connect, the payment details still show', (
    tester,
  ) async {
    await _pump(tester, const _NoProviderState());
    expect(find.text('details'), findsOneWidget);
  });

  testWidgets('without a connection the tile offers Connect Razorpay', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        currencyCode: 'INR',
        setup: razorpaySetup(connected: false),
      ),
    );

    expect(find.text('Not connected'), findsWidgets);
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
        OrganizerPaymentsState(currencyCode: 'INR', connectionError: error),
      );

      expect(find.text('Not connected'), findsNothing);
    });
  }

  testWidgets('a broken connection offers Reconnect', (tester) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        currencyCode: 'INR',
        setup: razorpaySetup(ready: false),
      ),
    );

    expect(find.text('Needs reconnecting'), findsOneWidget);
    expect(find.text('Not connected'), findsNothing);
    expect(
      find.textContaining(
        'so new bookings, memberships and form fees are paused',
      ),
      findsOneWidget,
    );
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
        currencyCode: 'INR',
        setup: razorpaySetup(
          status: HostFormPaymentConnectionStatus.connecting,
        ),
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
          currencyCode: 'INR',
          setup: razorpaySetup(mode: mode),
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
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('key-khalti'))).dy,
      lessThan(tester.getTopLeft(find.text('details')).dy),
    );
  });

  group('a US organizer sees their Stripe account as Stripe reports it', () {
    const stripe = CatalogPaymentProvider.stripe;
    OrganizerPaymentsState us(
      HostPaymentConnectionState? onboarded, {
      HostPaymentConnectionAction? running,
      Object? error,
    }) => OrganizerPaymentsState(
      currencyCode: 'USD',
      onboarded: onboarded,
      onboardedRunning: running,
      onboardedError: error,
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

    testWidgets('a command shows on its own button only, and another is sent '
        'to go after it', (tester) async {
      final calls = await _pump(
        tester,
        us(
          HostPaymentConnectionState.connecting,
          running: HostPaymentConnectionAction.connect,
        ),
      );
      expect(
        tester.widget<CatchButton>(button('connect')).status,
        CatchButtonStatus.loading,
      );
      expect(
        tester.widget<CatchButton>(button('refresh')).status,
        CatchButtonStatus.idle,
      );
      await tester.tap(button('refresh'));
      expect(calls.connections, [
        (stripe, HostPaymentConnectionAction.refresh),
      ]);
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
          matching: find.text('We couldn’t reach Stripe.'),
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

  testWidgets('every connection command carries its provider', (tester) async {
    final calls = await _pump(tester, _market('INR'));

    await tester.tap(find.byKey(const ValueKey('payments-razorpay-refresh')));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.refresh),
    ]);
  });

  testWidgets('Disconnect tapped while Check again runs is sent', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      _market('INR', running: HostFormPaymentConnectionAction.refresh),
    );
    CatchButton button(String name) => tester.widget<CatchButton>(
      find.byKey(ValueKey('payments-razorpay-$name')),
    );
    expect(button('refresh').status, CatchButtonStatus.loading);
    expect(button('disconnect').status, CatchButtonStatus.idle);
    await tester.tap(
      find.byKey(const ValueKey('payments-razorpay-disconnect')),
    );
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.disconnect),
    ]);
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
      const OrganizerPaymentsState(
        currencyCode: 'INR',
      ).connectionOf(CatalogPaymentProvider.razorpay),
      isNull,
    );
  });

  testWidgets('revoked Razorpay access says so and offers Reconnect', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      OrganizerPaymentsState(
        currencyCode: 'INR',
        setup: razorpaySetup(
          ready: false,
          lastErrorCode: 'authorizationRevoked',
        ),
      ),
    );
    expect(find.text('Needs reconnecting'), findsWidgets);
    expect(
      find.textContaining(
        'Razorpay no longer lets ${Brand.name} into your account',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('payments-razorpay-reconnect')));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.reconnect),
    ]);
  });
}
