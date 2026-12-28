import 'package:catch_events/domain/collection_methods.dart';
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

/// Getting paid in the market that prices in [currency].
OrganizerPaymentsState _market(String currency, {bool connected = true}) =>
    OrganizerPaymentsState(
      currencyCode: currency,
      setup: razorpaySetup(connected: connected),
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

  testWidgets('with no provider to connect, the payment QR still shows', (
    tester,
  ) async {
    await _pump(tester, const _NoProviderState());
    expect(find.byKey(const ValueKey('payments-row-transfer')), findsOneWidget);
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
    final transfer = find.byKey(const ValueKey('payments-row-transfer'));
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('key-khalti'))).dy,
      lessThan(tester.getTopLeft(transfer).dy),
    );
  });

  group('a US organizer sees their Stripe account as Stripe reports it', () {
    const stripe = CatalogPaymentProvider.stripe;
    OrganizerPaymentsState us(
      HostPaymentConnectionState? onboarded, {
      bool pending = false,
      Object? error,
    }) => OrganizerPaymentsState(
      currencyCode: 'USD',
      onboarded: onboarded,
      onboardedPending: pending,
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
        currencyCode: 'INR',
        setup: razorpaySetup(),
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
        "${Brand.name}'s access to your Razorpay account was removed",
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('payments-razorpay-reconnect')));
    expect(calls.connections, [
      (CatalogPaymentProvider.razorpay, HostPaymentConnectionAction.reconnect),
    ]);
  });
}
