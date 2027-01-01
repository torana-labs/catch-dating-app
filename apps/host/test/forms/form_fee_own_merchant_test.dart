import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/form_settings_payment_section.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

final _definition = HostFormDefinition.fromMap(const {
  'identityPolicy': 'phoneVerified',
  'title': 'Membership',
  'consent': {'consentCopy': 'Share answers with the organizer'},
});

HostFormPaymentSetupState _nepal({required bool ready}) =>
    HostFormPaymentSetupState(
      setup: HostFormPaymentSetup(
        available: true,
        connections: const [],
        collection: HostFormPaymentCollection(
          route: HostFormCollectionRoute.nepalDirect,
          mode: HostFormPaymentMode.test,
          currency: 'NPR',
          ready: ready,
        ),
      ),
    );

Future<AppLocalizations> _pumpSection(
  WidgetTester tester,
  HostFormPaymentSetupState state,
) async {
  await pumpFormsBody(
    tester,
    HostFormFeeSection(
      state: state,
      definition: _definition,
      onChanged: (_) {},
      onConnect: () {},
      onReconnect: () {},
      onRefresh: () {},
      onDisconnect: (_) {},
    ),
  );
  return tester.element(find.byType(HostFormFeeSection)).l10n;
}

void main() {
  test('the collection reads the route currency and refuses a bad one', () {
    final collection = HostFormPaymentCollection.fromMap(const {
      'route': 'nepalDirect',
      'mode': 'live',
      'currency': 'NPR',
      'ready': true,
    });
    expect(collection.currency, 'NPR');
    expect(collection.throughOwnMerchant, isTrue);
    // A server from before the currency field still parses.
    expect(
      HostFormPaymentCollection.fromMap(const {
        'route': 'razorpayOAuth',
        'mode': 'test',
        'ready': true,
      }).currency,
      isNull,
    );
    expect(
      () => HostFormPaymentCollection.fromMap(const {
        'route': 'nepalDirect',
        'mode': 'test',
        'currency': 'rupees',
        'ready': true,
      }),
      throwsFormatException,
    );
  });

  testWidgets('a Nepal organizer with a ready merchant account can add a '
      'fee, with no Razorpay connection or account choice', (tester) async {
    final l10n = await _pumpSection(tester, _nepal(ready: true));
    expect(find.text(l10n.hostFormPaymentOwnMerchantCollection), findsOne);
    expect(find.text(l10n.hostFormPaymentOwnMerchantCollectionHelp), findsOne);
    expect(
      find.byKey(const ValueKey<String>('host-form-connect')),
      findsNothing,
    );
    final edit = tester.widget<CatchButton>(
      find.byKey(const ValueKey<String>('host-form-fee-edit')),
    );
    expect(edit.onPressed, isNotNull);
  });

  testWidgets('until the merchant account is ready the fee cannot be added', (
    tester,
  ) async {
    final l10n = await _pumpSection(tester, _nepal(ready: false));
    expect(find.text(l10n.hostFormPaymentOwnMerchantSetupRequired), findsOne);
    final edit = tester.widget<CatchButton>(
      find.byKey(const ValueKey<String>('host-form-fee-edit')),
    );
    expect(edit.onPressed, isNull);
  });

  testWidgets('a route the app cannot set up yet says fees are not ready, '
      'without asking a Stripe organizer to connect Razorpay', (tester) async {
    final l10n = await _pumpSection(
      tester,
      const HostFormPaymentSetupState(
        setup: HostFormPaymentSetup(
          available: true,
          connections: [],
          collection: HostFormPaymentCollection(
            route: HostFormCollectionRoute.stripeConnectDirect,
            mode: HostFormPaymentMode.test,
            currency: 'USD',
            ready: false,
          ),
        ),
      ),
    );
    expect(find.text(l10n.hostFormPaymentNotReadyTitle), findsOne);
    expect(find.text(l10n.hostFormPaymentCollectionUnavailable), findsOne);
    expect(
      find.text(
        l10n.hostFormPaymentConnect(
          providerLabel: CatalogPaymentProvider.razorpay.label,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('the fee sheet prices the fee in the route currency and names '
      'no account', (tester) async {
    HostFormPayment? saved;
    await pumpFormsBody(
      tester,
      Builder(
        builder: (context) => GestureDetector(
          key: const ValueKey<String>('open-fee-sheet'),
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            saved = await showCatchBottomSheet<HostFormPayment>(
              context: context,
              builder: (_) => const HostFormFeeSheet(
                payment: null,
                connections: [],
                collectThroughOwnMerchant: true,
                collectionMode: HostFormPaymentMode.test,
                currency: 'NPR',
              ),
            );
          },
          child: const SizedBox(width: 200, height: 200),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('open-fee-sheet')));
    await pumpUntilFound(tester, find.byType(HostFormFeeSheet));
    await pumpFeatureUi(tester);
    final l10n = tester.element(find.byType(HostFormFeeSheet)).l10n;
    expect(find.text(l10n.hostFormPaymentOwnMerchantCollection), findsOne);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-form-fee-refund')),
        matching: find.byType(EditableText),
      ),
      'Refunded if the club cancels.',
    );
    final amount = find.descendant(
      of: find.byKey(const ValueKey<String>('host-form-fee-amount')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(amount, '0.99');
    await tester.pump();
    // It waits until the box is left: the number may still be on its way.
    expect(find.textContaining('Enter between'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('host-form-fee-save')));
    await pumpFeatureUi(tester);
    expect(saved, isNull);
    expect(find.textContaining('Enter between'), findsOne);
    await tester.enterText(amount, '200.50');
    await tester.pump();
    expect(find.textContaining('Enter between'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('host-form-fee-save')));
    await pumpFeatureUi(tester);
    expect(saved?.amountPaise, 20050);
    expect(saved?.currency, 'NPR');
    expect(saved?.connectionId, isNull);
  });
}
