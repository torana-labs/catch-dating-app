import 'package:catch_kernel/country_markets.dart';
import 'package:catch_kernel/currency_names.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_platform/forms/time_zone_field.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: child),
);

void main() {
  test('a contract gives the same limits in plain numbers', () {
    final limits = CatchContractConstraints
        .createPrivateEventSetupCallablePayloadBasicsName
        .limits;
    expect(limits.required, isTrue);
    expect(limits.maxLength, 120);
    expect(
      CatchContractConstraints
          .updateEventCallablePayloadFieldsCapacityLimit
          .limits
          .max,
      1000,
    );
  });

  test('every language the app speaks names the currencies', () {
    expect(
      currencyNameLanguages,
      containsAll(AppLocalizations.supportedLocales.map((l) => l.languageCode)),
    );
  });

  test('every zone the app starts in is in the list', () {
    expect(
      timeZoneIdentifiers(),
      containsAll(supportedCountryMarkets.map((market) => market.timeZone)),
    );
  });

  test('the hours from UTC follow summer time', () {
    expect(timeZoneOffsetLabel('Asia/Kolkata', DateTime(2027)), 'UTC+05:30');
    expect(
      timeZoneOffsetLabel('America/New_York', DateTime(2027)),
      'UTC-05:00',
    );
    expect(
      timeZoneOffsetLabel('America/New_York', DateTime(2027, 7)),
      'UTC-04:00',
    );
  });

  testWidgets('a zone is found by any city in it', (tester) async {
    String? picked;
    await tester.pumpWidget(
      _app(
        TimeZoneField(
          label: 'Time zone',
          value: 'America/New_York',
          on: DateTime(2027),
          onChanged: (zone) => picked = zone,
        ),
      ),
    );
    expect(find.text('New York'), findsOneWidget);
    await tester.tap(find.byType(TimeZoneField));
    await pumpFeatureUi(tester);
    expect(find.text('India · UTC+05:30'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mumbai');
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Kolkata'));
    await pumpFeatureUi(tester);
    expect(picked, 'Asia/Kolkata');
  });

  testWidgets('a currency is named, not typed as a code', (tester) async {
    String? picked;
    await tester.pumpWidget(
      _app(
        CurrencyField(
          label: 'Currency',
          value: 'INR',
          onChanged: (code) => picked = code,
        ),
      ),
    );
    expect(find.text('Indian Rupee'), findsOneWidget);
    await tester.tap(find.byType(CurrencyField));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Nepalese Rupee'));
    await pumpFeatureUi(tester);
    expect(picked, 'NPR');
  });

  testWidgets('a saved currency the app does not offer still shows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(CurrencyField(label: 'Currency', value: 'CHF', onChanged: (_) {})),
    );
    expect(find.text('CHF'), findsOneWidget);
  });
}
