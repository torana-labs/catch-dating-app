import 'package:catch_kernel/phone_countries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/phone_step.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the chip keeps the picked code outside the pinned countries', (
    tester,
  ) async {
    Future<void> show(String code) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PhoneCountryCodePicker(countryCode: code, onChanged: (_) {}),
        ),
      ),
    );

    for (final code in ['+91', '+44', '+61', '+971']) {
      await show(code);
      await tester.pump();
      expect(find.text(code), findsOneWidget);
    }
  });

  testWidgets('a picked country stays chosen when others share its code', (
    tester,
  ) async {
    var code = '+91';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PhoneCountryCodePicker(
              countryCode: code,
              onChanged: (picked) => setState(() => code = picked),
            ),
          ),
        ),
      ),
    );
    String chosen() => tester
        .widgetList<CatchMenuRow<String>>(find.byType(CatchMenuRow<String>))
        .singleWhere((row) => row.item.selected)
        .item
        .label;

    await tester.tap(find.byType(PhoneCountryCodePicker));
    await pumpFeatureUi(tester);
    expect(chosen(), 'India (+91)');
    await tester.enterText(find.byType(TextField), 'canada');
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Canada (+1)'));
    await pumpFeatureUi(tester);
    expect(code, '+1');

    await tester.tap(find.byType(PhoneCountryCodePicker));
    await pumpFeatureUi(tester);
    expect(chosen(), 'Canada (+1)');
  });

  test('every language the app speaks has its own country names', () {
    expect(
      countryNameLanguages,
      containsAll(AppLocalizations.supportedLocales.map((l) => l.languageCode)),
    );
  });
}
