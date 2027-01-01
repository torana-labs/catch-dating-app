import 'package:catch_kernel/currency_names.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/forms/currency_field.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: child),
);

void main() {
  test('every language the app speaks names the currencies', () {
    expect(
      currencyNameLanguages,
      containsAll(AppLocalizations.supportedLocales.map((l) => l.languageCode)),
    );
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
