import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/organizer/payment_details_section.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

/// The organizer's own payment details on Getting paid.
void main() {
  test('payment links require canonical public HTTPS URLs', () {
    expect(isCanonicalPublicPaymentPageUrl('https://example.com/pay'), isTrue);
    for (final value in [
      'http://example.com/pay',
      'https://user:pass@example.com/pay',
      'https://localhost/pay',
      'https://127.0.0.1/pay',
      'https://[::1]/pay',
      'https://example.local/pay',
      'https://example.com:8443/pay',
      'https://example.com/pay#private',
      'https://example.com/pay ',
      'https://example.com/${List.filled(2049, 'a').join()}',
    ]) {
      expect(isCanonicalPublicPaymentPageUrl(value), isFalse, reason: value);
    }
  });

  testWidgets('a new payment link needs explicit host confirmation', (
    tester,
  ) async {
    const methods = OrganizerCollectionMethods(
      localTransfer: LocalTransferMethod(
        enabled: true,
        rail: 'upi',
        payee: 'host@okbank',
      ),
      cashEnabled: true,
    );
    final saved = <OrganizerCollectionMethods>[];
    await _pump(
      tester,
      collectionMethods: methods,
      onCollectionMethods: saved.add,
    );
    await _showAll(tester);
    expect(find.text('Payment link'), findsOneWidget);
    final input = await _entry(tester, 'event-defaults-payment-link-null');
    await tester.enterText(input, 'https://example.com/pay');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(find.text('Confirm reusable payment page'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    expect(saved, isEmpty);

    await tester.enterText(input, 'https://example.com/pay');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Confirm reusable page'));
    await pumpFeatureUi(tester);
    expect(
      saved.single.paymentLink,
      const PaymentLink.on('https://example.com/pay'),
    );
    expect(saved.single.localTransfer, methods.localTransfer);
    expect(saved.single.cashEnabled, isTrue);
  });

  testWidgets('an emptied payment link turns off without a confirmation', (
    tester,
  ) async {
    final saved = <OrganizerCollectionMethods>[];
    await _pump(
      tester,
      collectionMethods: const OrganizerCollectionMethods(
        paymentLink: PaymentLink.on('https://example.com/pay'),
        cashEnabled: true,
      ),
      onCollectionMethods: saved.add,
    );
    final input = await _entry(
      tester,
      'event-defaults-payment-link-https://example.com/pay',
    );
    await tester.enterText(input, '  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(find.text('Confirm reusable payment page'), findsNothing);
    expect(saved.single.paymentLink, PaymentLink.off);
    expect(saved.single.cashEnabled, isTrue);
  });

  testWidgets('a new UPI ID is checked, read back and then saved beside the '
      'other methods', (tester) async {
    const link = PaymentLink.on('https://example.com/pay');
    final saved = <OrganizerCollectionMethods>[];
    await _pump(
      tester,
      collectionMethods: const OrganizerCollectionMethods(
        paymentLink: link,
        cashEnabled: true,
      ),
      onCollectionMethods: saved.add,
    );
    expect(find.text('UPI ID'), findsOneWidget);
    final input = await _entry(tester, 'event-defaults-payee-null');
    Future<void> submit(String value) async {
      await tester.enterText(input, value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFeatureUi(tester);
    }

    await submit('riverside');
    expect(find.text('Check your UPI ID'), findsNothing);
    expect(saved, isEmpty);

    await submit(' riverside@okbank ');
    expect(find.text('Check your UPI ID'), findsOneWidget);
    expect(find.textContaining('straight to riverside@okbank'), findsOneWidget);
    await tester.tap(find.text('It’s right'));
    await pumpFeatureUi(tester);
    expect(
      saved.single,
      const OrganizerCollectionMethods(
        paymentLink: link,
        localTransfer: LocalTransferMethod(
          enabled: true,
          rail: 'upi',
          payee: 'riverside@okbank',
        ),
        cashEnabled: true,
      ),
    );
  });

  testWidgets('an emptied UPI ID turns transfers off', (tester) async {
    final saved = <OrganizerCollectionMethods>[];
    await _pump(
      tester,
      collectionMethods: const OrganizerCollectionMethods(
        localTransfer: LocalTransferMethod(
          enabled: true,
          rail: 'upi',
          payee: 'riverside@okbank',
        ),
      ),
      onCollectionMethods: saved.add,
    );
    final input = await _entry(tester, 'event-defaults-payee-riverside@okbank');
    await tester.enterText(input, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(saved.single.localTransfer, LocalTransferMethod.off);
  });

  testWidgets('text defaults save trimmed, and a bad currency is refused', (
    tester,
  ) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(tester, onChange: saved.add);
    final currency = await _entry(tester, 'event-defaults-currency-null');
    await tester.enterText(currency, 'R1');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(saved, isEmpty);
    await tester.enterText(currency, 'inr');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(saved.last.currency, 'INR');

    await _showAll(tester);
    final instructions = await _entry(
      tester,
      'event-defaults-instructions-null',
    );
    await tester.enterText(instructions, '  Pay at the door  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(saved.last.paymentInstructions, 'Pay at the door');
  });

  testWidgets('the currency field suggests the market currency', (
    tester,
  ) async {
    final l10n = AppLocalizationsEn();
    await _pump(tester, marketCurrency: 'NPR');
    expect(_currencyHint('NPR'), findsOneWidget);
    expect(_currencyHint('INR'), findsNothing);
    expect(find.text(l10n.hostsEventDefaultsCurrency), findsOneWidget);

    await _pump(tester);
    expect(_currencyHint('INR'), findsOneWidget);
  });

  testWidgets('a saved currency fills the field over the market', (
    tester,
  ) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(
      tester,
      marketCurrency: 'NPR',
      preferences: const ManagerEventSetupPreferences(currency: 'USD'),
      onChange: saved.add,
    );
    final currency = await _entry(tester, 'event-defaults-currency-USD');
    expect(
      tester.widget<EditableText>(_editable(currency)).controller.text,
      'USD',
    );
    // Emptied, the defaults go back to the market currency, unsaved.
    await tester.enterText(currency, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(saved.single.currency, isNull);
  });

  testWidgets('where guests scan the host’s own QR, it says whose it is and '
      'can be removed', (tester) async {
    await _pump(tester, marketCurrency: 'NPR');
    expect(find.text('Payment QR'), findsOneWidget);
    expect(find.textContaining('Guests scan it to pay you'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('event-defaults-payment-qr-remove')),
      findsNothing,
    );

    final saved = <OrganizerCollectionMethods>[];
    await _pump(
      tester,
      marketCurrency: 'NPR',
      collectionMethods: OrganizerCollectionMethods(
        localTransfer: LocalTransferMethod(
          enabled: true,
          rail: 'nepalQr',
          payee: CatalogTransferRail.nepalQr.payeeExample,
        ),
      ),
      onCollectionMethods: saved.add,
    );
    expect(find.text('Pays LANTERN LANE'), findsOneWidget);
    // The text inside the code is never shown.
    expect(find.textContaining('000201'), findsNothing);
    final remove = find.byKey(
      const ValueKey('event-defaults-payment-qr-remove'),
    );
    await ensureCentered(tester, remove);
    await tester.tap(remove);
    await pumpFeatureUi(tester);
    expect(saved.single.localTransfer, LocalTransferMethod.off);
  });

  testWidgets('how guests usually pay saves on tap, and can go back to '
      'choosing on each event', (tester) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(
      tester,
      preferences: const ManagerEventSetupPreferences(
        collectionPreference: EventCollectionPreference.catchCheckout,
      ),
      onChange: saved.add,
    );
    await tester.tap(
      find.byKey(const ValueKey('host-event-defaults-manualInstructions')),
    );
    await tester.tap(
      find.byKey(const ValueKey('event-defaults-clear-collection')),
    );
    expect(saved.map((next) => next.collectionPreference), [
      EventCollectionPreference.manualInstructions,
      null,
    ]);
  });

  testWidgets('only the details the chosen way needs, or that are filled in, '
      'show until the host asks for the others', (tester) async {
    Future<void> pump(
      EventCollectionPreference? chosen, {
      String? instructions,
    }) => _pump(
      tester,
      preferences: ManagerEventSetupPreferences(
        collectionPreference: chosen,
        paymentInstructions: instructions,
      ),
    );
    final link = find.text('Payment link');
    final words = find.text('Payment instructions');

    await pump(EventCollectionPreference.reusablePage);
    expect(link, findsOneWidget);
    expect(words, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(EventCollectionPreference.manualInstructions);
    expect(link, findsNothing);
    expect(words, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pump(
      EventCollectionPreference.catchCheckout,
      instructions: 'Pay at the door',
    );
    expect(link, findsNothing);
    expect(words, findsOneWidget);
    await _showAll(tester);
    expect(link, findsOneWidget);
    expect(find.byKey(const ValueKey('payment-details-all')), findsNothing);
  });

  testWidgets('a save that was not confirmed offers Retry, and nothing else '
      'changes until it goes through', (tester) async {
    var retries = 0;
    final saved = <Object>[];
    await _pump(
      tester,
      preferences: const ManagerEventSetupPreferences(
        collectionPreference: EventCollectionPreference.catchCheckout,
      ),
      onChange: saved.add,
      onCollectionMethods: saved.add,
      onRetryUpdate: () => retries++,
    );
    await tester.tap(
      find.byKey(const ValueKey('host-event-defaults-manualInstructions')),
    );
    expect(saved, isEmpty);
    await tester.tap(find.text('Save it again'));
    expect(retries, 1);
  });

  testWidgets('details that can’t be read say so and offer to try again', (
    tester,
  ) async {
    var retries = 0;
    await pumpOrganizerBody(
      tester,
      CatchPageBody.screen(
        child: OrganizerPaymentDetailsSectionList(
          state: const HostEventDefaultsState(
            status: HostEventDefaultsStatus.error,
          ),
          onRetry: () => retries++,
        ),
      ),
    );
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });

  testWidgets('the details stay readable at 360px and 2x text', (tester) async {
    await _pump(tester, textScale: 2, size: const Size(360, 800));
    await _showAll(tester);
    await tester.ensureVisible(find.text('Payment link'));
    await pumpFeatureUi(tester);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  ManagerEventSetupPreferences preferences =
      const ManagerEventSetupPreferences(),
  ValueChanged<ManagerEventSetupPreferences>? onChange,
  OrganizerCollectionMethods collectionMethods =
      OrganizerCollectionMethods.allOff,
  ValueChanged<OrganizerCollectionMethods>? onCollectionMethods,
  VoidCallback? onRetryUpdate,
  String marketCurrency = defaultCurrencyCode,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) => pumpOrganizerBody(
  tester,
  CatchPageBody.screen(
    child: OrganizerPaymentDetailsSectionList(
      state: HostEventDefaultsState(
        status: HostEventDefaultsStatus.ready,
        preferences: preferences,
        collectionMethods: collectionMethods,
      ),
      onChange: onChange,
      onCollectionMethods: onCollectionMethods,
      onRetryUpdate: onRetryUpdate,
      marketCurrency: marketCurrency,
      onRetry: () {},
    ),
  ),
  size: size,
  textScale: textScale,
);

/// Brings the ways to be paid that the chosen one doesn't need.
Future<void> _showAll(WidgetTester tester) async {
  final more = find.byKey(const ValueKey('payment-details-all'));
  await tester.ensureVisible(more);
  await pumpFeatureUi(tester);
  await tester.tap(more);
  await pumpFeatureUi(tester);
}

Future<Finder> _entry(WidgetTester tester, String key) async {
  final field = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(field);
  return find.descendant(
    of: field,
    matching: find.byKey(const ValueKey('catch-field-text-entry')),
  );
}

Finder _editable(Finder entry) =>
    find.descendant(of: entry, matching: find.byType(EditableText));

/// The empty currency field, showing [hint].
Finder _currencyHint(String hint) => find.descendant(
  of: find.byKey(const ValueKey<String>('event-defaults-currency-null')),
  matching: find.text(hint),
);
