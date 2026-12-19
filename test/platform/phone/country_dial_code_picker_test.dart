import 'package:catch_platform/phone/country_dial_code_picker.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _picker = ValueKey('picker');

Widget _host({
  required List<String> picked,
  bool embedded = true,
  bool enabled = true,
  String dialCode = '+91',
  String countryIso = 'IN',
}) => MaterialApp(
  theme: CatchTheme.light,
  // As AppRouterRoot does: country_code_picker still uses SDK Material.
  // ignore: deprecated_member_use
  builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: CountryDialCodePicker(
        key: _picker,
        dialCode: dialCode,
        countryIso: countryIso,
        searchHint: 'Search countries',
        favorites: const ['IN', 'NP'],
        enabled: enabled,
        embedded: embedded,
        onChanged: picked.add,
      ),
    ),
  ),
);

void main() {
  testWidgets('embedded, the chip shows the chosen dial code and a chevron', (
    tester,
  ) async {
    await tester.pumpWidget(_host(picked: []));

    expect(find.text('+91'), findsOneWidget);
    expect(find.byIcon(CatchIcons.expand), findsOneWidget);
    expect(find.byType(CatchControlSurface), findsNothing);
    expect(
      tester.getSize(find.byKey(_picker)).height,
      greaterThanOrEqualTo(CatchField.mdControlHeight),
    );
  });

  testWidgets('the country follows the ISO code, not the dial code', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(picked: [], dialCode: '+1', countryIso: 'CA'),
    );

    final picker = tester.widget<CountryCodePicker>(
      find.byType(CountryCodePicker),
    );
    expect(picker.initialSelection, 'CA');
    expect(picker.favorite, ['IN', 'NP']);
  });

  testWidgets('standing alone, it sits on a control surface a name wide', (
    tester,
  ) async {
    await tester.pumpWidget(_host(picked: [], embedded: false));

    expect(find.byType(CatchControlSurface), findsOneWidget);
    expect(find.byIcon(CatchIcons.expand), findsNothing);
    expect(
      tester.getSize(find.byKey(_picker)).width,
      greaterThanOrEqualTo(CatchLayout.countryCodeSelectorWidth),
    );
  });

  testWidgets('a tap opens the list with its search line and favorites, and a '
      'pick reports its dial code', (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(_host(picked: picked));

    await tester.tap(find.byKey(_picker));
    await pumpUntilFound(tester, find.text('Search countries'));
    expect(find.text('Search countries'), findsOneWidget);

    // Favorites lead the list; with no country localizations it names each
    // country in its own language, so pick by dial code.
    await tester.tap(find.textContaining('+977'));
    await pumpFeatureUi(tester);

    expect(picked, ['+977']);
    expect(find.text('+977'), findsOneWidget);
  });

  testWidgets('disabled, a tap opens nothing', (tester) async {
    await tester.pumpWidget(_host(picked: [], enabled: false));

    // The chip ignores pointers, so tap its place rather than the widget.
    await tester.tapAt(tester.getCenter(find.byKey(_picker)));
    await pumpFeatureUi(tester);

    expect(find.text('Search countries'), findsNothing);
  });
}
