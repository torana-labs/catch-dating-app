import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/organizer/payment_details_section.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

final _save = find.byKey(const ValueKey<String>('payment-detail-save'));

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
    final input = await _entry(tester, 'event-defaults-payment-link');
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
    final input = await _entry(tester, 'event-defaults-payment-link');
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
    final input = await _entry(tester, 'event-defaults-payee');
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
    final input = await _entry(tester, 'event-defaults-payee');
    await tester.enterText(input, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFeatureUi(tester);
    expect(saved.single.localTransfer, LocalTransferMethod.off);
  });

  testWidgets('a detail saves only by its own Save, which says what is wrong '
      'with it', (tester) async {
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
    final input = await _entry(tester, 'event-defaults-payee');
    expect(_save, findsNothing);

    // Leaving an emptied box doesn't take the way to pay away from guests.
    await tester.enterText(input, '');
    FocusManager.instance.primaryFocus!.unfocus();
    await pumpFeatureUi(tester);
    expect(saved, isEmpty);

    await tester.enterText(input, 'riverside');
    await tester.pump();
    expect(find.textContaining('Enter your UPI ID'), findsNothing);
    await tester.tap(_save);
    await pumpFeatureUi(tester);
    expect(find.textContaining('Enter your UPI ID'), findsOneWidget);
    expect(saved, isEmpty);

    await tester.enterText(input, 'riverside@okbank');
    await tester.pump();
    expect(_save, findsNothing);
    await tester.enterText(input, '');
    await tester.pump();
    await tester.tap(_save);
    expect(saved.single.localTransfer, LocalTransferMethod.off);
  });

  testWidgets('typing goes on while another change is saved', (tester) async {
    await _pump(tester, onCollectionMethods: (_) {});
    final input = await _entry(tester, 'event-defaults-payee');
    await tester.enterText(input, 'riverside@ok');
    // A save locks what sends, not what is typed.
    await _pump(tester);
    await tester.enterText(input, 'riverside@okbank');
    await tester.pump();
    expect(tester.widget<CatchButton>(_save).onPressed, isNull);
    expect(
      tester.widget<TextField>(input).controller!.text,
      'riverside@okbank',
    );
  });

  testWidgets('while a change is saved the rest can still be changed', (
    tester,
  ) async {
    final sent = <Object>[];
    await _pump(
      tester,
      saving: true,
      onChange: sent.add,
      onCollectionMethods: sent.add,
    );
    final row = find.byKey(const ValueKey('host-event-defaults-reusablePage'));
    expect(tester.widget<CatchChoiceRow>(row).onTap, isNotNull);
    await tester.tap(row);
    expect(sent, hasLength(1));
    final input = await _entry(tester, 'event-defaults-payee');
    await tester.enterText(input, 'riverside@okbank');
    await tester.pump();
    await tester.tap(_save);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('It’s right'));
    await pumpFeatureUi(tester);
    expect(sent, hasLength(2));
  });

  testWidgets('text defaults save trimmed', (tester) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(tester, onChange: saved.add);
    await _showAll(tester);
    final instructions = await _entry(tester, 'event-defaults-instructions');
    await tester.enterText(instructions, '  Pay at the door  ');
    await tester.pump();
    expect(saved, isEmpty);
    await tester.tap(_save);
    await pumpFeatureUi(tester);
    expect(saved.last.paymentInstructions, 'Pay at the door');
  });

  testWidgets('the currency is the market’s until one is picked from the '
      'list', (tester) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(tester, marketCurrency: 'NPR', onChange: saved.add);
    final field = find.byType(CurrencyField);
    expect(tester.widget<CurrencyField>(field).value, 'NPR');

    await tester.ensureVisible(field);
    await tester.tap(field);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Indian Rupee'));
    await pumpFeatureUi(tester);
    expect(saved.single.currency, 'INR');
  });

  testWidgets('a saved currency shows over the market', (tester) async {
    await _pump(
      tester,
      marketCurrency: 'NPR',
      preferences: const ManagerEventSetupPreferences(currency: 'USD'),
    );
    expect(
      tester.widget<CurrencyField>(find.byType(CurrencyField)).value,
      'USD',
    );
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
  bool saving = false,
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
      saving: saving,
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
