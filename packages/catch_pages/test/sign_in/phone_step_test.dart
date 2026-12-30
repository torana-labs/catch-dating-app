import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/phone_step.dart';
import 'package:catch_platform/theme/app_theme.dart';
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
        // As AppRouterRoot does: country_code_picker still uses SDK Material.
        builder: (context, child) =>
            // ignore: deprecated_member_use
            MaterialUiCompatibilityBridge(child: child!),
        home: Scaffold(
          body: PhoneCountryCodePicker(
            countryCode: code,
            embedded: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    for (final code in ['+91', '+44', '+61', '+971']) {
      await show(code);
      await tester.pump();
      expect(find.text(code), findsOneWidget);
    }
  });
}
