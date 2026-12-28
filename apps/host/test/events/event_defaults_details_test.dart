import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_details_body.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The text and number event defaults editor. These carry the old organiser
/// workspace's manager preferences section tests onto its redesigned home.
void main() {
  test('defaults can set and clear without public serialization', () {
    const original = ManagerEventSetupPreferences(
      timezone: 'Asia/Kolkata',
      usualDurationMinutes: 90,
      offerValidityMinutes: 1440,
      collectionPreference: EventCollectionPreference.reusablePage,
      currency: 'INR',
      offerMessageTemplate: 'Review this event',
      paymentInstructions: 'Pay after approval',
    );
    final cleared = original.copyWith(
      collectionPreference: null,
      paymentInstructions: null,
    );
    expect(cleared.usualDurationMinutes, 90);
    expect(cleared.timezone, 'Asia/Kolkata');
    expect(cleared.collectionPreference, isNull);
    expect(cleared.paymentInstructions, isNull);
    final publicOrganizerJson = const OrganizerHostDefaults(
      timezone: 'Asia/Kolkata',
      revision: 7,
    ).toJson();
    for (final key in [
      'eventSetup',
      'paymentInstructions',
      'reusablePaymentPage',
      'timezone',
      'revision',
    ]) {
      expect(publicOrganizerJson.keys, isNot(contains(key)));
    }
    final serverRead = OrganizerHostDefaults.fromJson({
      ...publicOrganizerJson,
      'timezone': 'Asia/Kolkata',
      'revision': 7,
    });
    expect(serverRead.timezone, 'Asia/Kolkata');
    expect(serverRead.revision, 7);
  });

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

    await _pump(tester, marketCurrency: 'INR');
    expect(_currencyHint('INR'), findsOneWidget);
  });

  testWidgets('an empty time zone shows the market’s as its example', (
    tester,
  ) async {
    await _pump(tester, marketTimeZone: 'Asia/Kathmandu');
    final field = find.byKey(
      const ValueKey<String>('event-defaults-timezone-null'),
    );
    expect(
      find.descendant(of: field, matching: find.text('Asia/Kathmandu')),
      findsOneWidget,
    );
    expect(find.text('Asia/Kolkata'), findsNothing);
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

  testWidgets('set defaults can go back to choosing on each event', (
    tester,
  ) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(
      tester,
      preferences: const ManagerEventSetupPreferences(
        usualDurationMinutes: 90,
        offerValidityMinutes: 60,
        preferredVenueId: 'venue-1',
        collectionPreference: EventCollectionPreference.catchCheckout,
      ),
      onChange: saved.add,
    );
    expect(find.text('1h 30m'), findsOneWidget);
    for (final key in [
      'event-defaults-clear-duration',
      'event-defaults-clear-venue',
      'event-defaults-clear-validity',
      'event-defaults-clear-collection',
    ]) {
      await tester.ensureVisible(find.byKey(ValueKey<String>(key)));
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await tester.pump();
    }
    expect(saved[0].usualDurationMinutes, isNull);
    expect(saved[1].preferredVenueId, isNull);
    expect(saved[2].offerValidityMinutes, isNull);
    expect(saved[3].collectionPreference, isNull);
  });

  testWidgets('a host chooses their usual venue from their saved places', (
    tester,
  ) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(
      tester,
      venues: [_venue('mill', 'Mill Hall'), _venue('pier', 'Pier Court')],
      onChange: saved.add,
    );
    expect(find.text('Usual venue'), findsOneWidget);
    final field = find.byKey(const ValueKey<String>('event-defaults-venue'));
    await tester.ensureVisible(field);
    await tester.tap(find.text('Usual venue'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Pier Court'));
    await pumpFeatureUi(tester);
    expect(saved.single.preferredVenueId, 'pier');
  });

  testWidgets('the usual venue shows by name and can be cleared', (
    tester,
  ) async {
    const chosen = ManagerEventSetupPreferences(preferredVenueId: 'mill');
    await _pump(
      tester,
      preferences: chosen,
      venues: [_venue('mill', 'Mill Hall')],
    );
    expect(find.text('Mill Hall'), findsWidgets);
    expect(
      find.byKey(const ValueKey<String>('event-defaults-clear-venue')),
      findsOneWidget,
    );
    // A place since removed can still be cleared.
    await _pump(tester, preferences: chosen, venues: const []);
    expect(find.text('Chosen'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('event-defaults-clear-venue')),
      findsOneWidget,
    );
  });

  testWidgets('with no saved places it says where to save one', (tester) async {
    await _pump(tester, venues: const []);
    expect(
      find.text(AppLocalizationsEn().hostEventsDefaultsVenueNone),
      findsOneWidget,
    );
    // Not while they are still being read.
    await _pump(tester);
    expect(
      find.text(AppLocalizationsEn().hostEventsDefaultsVenueNone),
      findsNothing,
    );
    expect(find.text('Usual venue'), findsOneWidget);
  });

  testWidgets('without a save handler the defaults are read-only', (
    tester,
  ) async {
    await _pump(
      tester,
      preferences: const ManagerEventSetupPreferences(usualDurationMinutes: 90),
    );
    final clear = tester.widget<CatchField>(
      find.byKey(const ValueKey<String>('event-defaults-clear-duration')),
    );
    expect(clear.onTap, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unresolved save is called out above the read-only editor', (
    tester,
  ) async {
    await _pump(tester, unresolved: true);
    expect(find.text('Previous defaults save unresolved'), findsOneWidget);
  });

  testWidgets('the editor stays scrollable at 360px and 2x text', (
    tester,
  ) async {
    await _pump(tester, size: const Size(360, 800), textScale: 2);
    await tester.ensureVisible(find.text('Payment link'));
    await pumpFeatureUi(tester);
    expect(find.text('Payment link'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('event defaults open the editor and the event policy', (
    tester,
  ) async {
    var edits = 0;
    var policy = 0;
    tester.view.physicalSize = const Size(390, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        CatchRoot(
          child: CatchScreen(
            body: HostEventDefaultsBody(
              state: const HostEventDefaultsState(
                status: HostEventDefaultsStatus.ready,
                preferences: ManagerEventSetupPreferences(),
              ),
              onCollection: (_) {},
              onEdit: () => edits++,
              onEditPolicy: () => policy++,
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Payment link'));
    await tester.tap(find.text('Payment link'));
    expect(edits, 1);
    await tester.ensureVisible(find.text('Admission'));
    await tester.tap(find.text('Admission'));
    expect(policy, 1);
  });
}

Widget _app(Widget home, {double textScale = 1}) => MaterialApp(
  theme: CatchTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: home,
);

OrganizerEventVenue _venue(String id, String name) => OrganizerEventVenue(
  organizerId: 'organizer-1',
  venueId: id,
  label: name,
  meetingLocation: EventMeetingLocation(
    name: name,
    latitude: 19.05,
    longitude: 72.83,
  ),
  status: OrganizerEventVenueStatus.active,
);

Future<void> _pump(
  WidgetTester tester, {
  ManagerEventSetupPreferences preferences =
      const ManagerEventSetupPreferences(),
  ValueChanged<ManagerEventSetupPreferences>? onChange,
  OrganizerCollectionMethods collectionMethods =
      OrganizerCollectionMethods.allOff,
  ValueChanged<OrganizerCollectionMethods>? onCollectionMethods,
  bool unresolved = false,
  List<OrganizerEventVenue>? venues,
  String? marketCurrency,
  String marketTimeZone = defaultTimeZone,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      CatchRoot(
        child: CatchScreen(
          body: HostEventDefaultsDetailsBody(
            state: HostEventDefaultsState(
              status: HostEventDefaultsStatus.ready,
              preferences: preferences,
              collectionMethods: collectionMethods,
            ),
            onChange: onChange,
            onCollectionMethods: onCollectionMethods,
            unresolved: unresolved,
            venues: venues,
            marketCurrency: marketCurrency ?? defaultCurrencyCode,
            marketTimeZone: marketTimeZone,
            onRetry: () {},
          ),
        ),
      ),
      textScale: textScale,
    ),
  );
  await tester.pump();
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
