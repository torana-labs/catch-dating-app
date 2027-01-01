import 'package:catch_kernel/country_markets.dart';
import 'package:catch_platform/forms/time_zone_field.dart';
import 'package:catch_platform/time/time_zone_catalog.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every zone the app starts in is in the list, once', () {
    final zones = timeZoneIdentifiers();
    expect(
      zones,
      containsAll(supportedCountryMarkets.map((market) => market.timeZone)),
    );
    expect(zones.toSet(), hasLength(zones.length));
    expect(zones, isNot(contains('US/Pacific')));
  });

  Future<List<String?>> pump(WidgetTester tester, String? value) async {
    final picked = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: TimeZoneField(
            label: 'Time zone',
            value: value,
            on: DateTime(2027),
            optional: true,
            placeholder: 'Kolkata',
            onChanged: picked.add,
          ),
        ),
      ),
    );
    return picked;
  }

  for (final (search, place) in [
    ('new delhi', 'Kolkata'),
    ('india', 'Kolkata'),
    ('san francisco', 'Los Angeles'),
    ('Asia/Kathmandu', 'Kathmandu'),
  ]) {
    testWidgets('"$search" finds $place', (tester) async {
      await pump(tester, 'Europe/London');
      await tester.tap(find.byType(TimeZoneField));
      await pumpFeatureUi(tester);
      await tester.enterText(find.byType(TextField), search);
      await pumpFeatureUi(tester);
      expect(
        find.descendant(
          of: find.byType(CatchSearchSheet<String>),
          matching: find.text(place),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('a zone is found by any city in it', (tester) async {
    final picked = await pump(tester, 'America/New_York');
    expect(find.text('New York'), findsOneWidget);
    await tester.tap(find.byType(TimeZoneField));
    await pumpFeatureUi(tester);
    expect(find.text('India · UTC+05:30'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mumbai');
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Kolkata'));
    await pumpFeatureUi(tester);
    expect(picked, ['Asia/Kolkata']);
  });

  testWidgets('a saved zone that no longer exists still shows', (tester) async {
    await pump(tester, 'US/Pacific');
    expect(find.text('Pacific'), findsOneWidget);
  });

  testWidgets('an empty one shows the zone that counts meanwhile', (
    tester,
  ) async {
    await pump(tester, null);
    expect(find.text('Kolkata'), findsOneWidget);
  });
}
