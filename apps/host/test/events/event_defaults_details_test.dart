import 'package:catch_events/domain/event_meeting_location.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_events/domain/organizer_event_venue.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_price_field.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/events/offer_validity_text.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The time, place, offer and refund defaults on Event defaults.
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
      ),
      onChange: saved.add,
    );
    expect(find.text('1h 30m'), findsOneWidget);
    for (final (title, key) in [
      ('Usual duration', 'event-defaults-clear-duration'),
      ('Usual venue', 'event-defaults-clear-venue'),
      ('How long an offer stays open', 'event-defaults-clear-validity'),
    ]) {
      await _open(tester, title);
      await tester.ensureVisible(find.byKey(ValueKey<String>(key)));
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await pumpFeatureUi(tester);
    }
    expect(saved[0].usualDurationMinutes, isNull);
    expect(saved[1].preferredVenueId, isNull);
    expect(saved[2].offerValidityMinutes, isNull);
  });

  test(
    'an offer stays open for days and hours, not minutes by the thousand',
    () {
      final l10n = AppLocalizationsEn();
      expect(
        [
          for (final minutes in [30, 60, 90, 120, 1440, 10080])
            hostOfferValidityText(l10n, minutes),
        ],
        ['30 min', '1 hour', '90 min', '2 hours', '1 day', '7 days'],
      );
    },
  );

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
    await _open(tester, 'Usual venue');
    expect(
      find.byKey(const ValueKey<String>('event-defaults-clear-venue')),
      findsOneWidget,
    );
    // A place since removed can still be cleared.
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, preferences: chosen, venues: const []);
    expect(find.text('Chosen'), findsOneWidget);
    await _open(tester, 'Usual venue');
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
    await _open(tester, 'Usual duration');
    final choices = tester.widget<CatchChoiceInput<int?>>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('event-defaults-duration')),
        matching: find.byType(CatchChoiceInput<int?>),
      ),
    );
    expect(choices.onChanged, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unresolved save is called out above the read-only editor', (
    tester,
  ) async {
    await _pump(tester, onRetryUpdate: () {});
    expect(
      find.text('We’re not sure your last change was saved'),
      findsOneWidget,
    );
  });

  testWidgets('the editor stays scrollable at 360px and 2x text', (
    tester,
  ) async {
    await _pump(tester, size: const Size(360, 800), textScale: 2);
    await tester.ensureVisible(find.text('Usual venue'));
    await pumpFeatureUi(tester);
    expect(find.text('Usual venue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a host who can’t change prices reads the starting price and '
      'who can’t', (tester) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(tester, onChange: saved.add, canPrice: false);
    expect(find.text('Needs “Change how you get paid”'), findsOneWidget);
    final price = tester.widget<HostEventDefaultPriceField>(
      find.byKey(const ValueKey<String>('host-event-defaults-price')),
    );
    expect(price.onSave, isNull);
    final places = tester.widget<CatchStepper>(
      find.byKey(const ValueKey<String>('host-event-defaults-places')),
    );
    expect(places.enabled, isTrue);
  });

  testWidgets('one refund choice: the organizer’s earlier one shows until '
      'they choose here', (tester) async {
    final saved = <ManagerEventSetupPreferences>[];
    await _pump(tester, onChange: saved.add, fallbackRefund: 'strict');
    CatchChoiceTile tile(String choice) => tester.widget<CatchChoiceTile>(
      find.byKey(ValueKey<String>('host-event-defaults-refund-$choice')),
    );
    expect(tile('strict').selected, isTrue);
    await tester.tap(find.text('No refunds'));
    expect(saved, isEmpty);
    tile('flexible').onTap!();
    expect(saved.single.refundPolicy, 'flexible');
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

/// Opens the setting called [title].
Future<void> _open(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.tap(find.text(title));
  await pumpFeatureUi(tester);
}

Future<void> _pump(
  WidgetTester tester, {
  ManagerEventSetupPreferences preferences =
      const ManagerEventSetupPreferences(),
  ValueChanged<ManagerEventSetupPreferences>? onChange,
  VoidCallback? onRetryUpdate,
  bool canPrice = true,
  String? fallbackRefund,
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
          body: HostEventDefaultsBody(
            state: HostEventDefaultsState(
              status: HostEventDefaultsStatus.ready,
              preferences: preferences,
            ),
            onChange: onChange,
            onRetryUpdate: onRetryUpdate,
            canPrice: canPrice,
            fallbackRefund: fallbackRefund,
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
