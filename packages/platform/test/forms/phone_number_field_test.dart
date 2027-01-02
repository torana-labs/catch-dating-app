import 'package:catch_kernel/phone_countries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Held extends StatefulWidget {
  const _Held(this.start, this.heard);

  final PhoneParts start;
  final List<PhoneParts> heard;

  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  late PhoneParts _value = widget.start;

  @override
  Widget build(BuildContext context) => PhoneNumberField(
    label: 'Phone',
    value: _value,
    onChanged: (value) {
      widget.heard.add(value);
      setState(() => _value = value);
    },
  );
}

Future<List<PhoneParts>> _pump(WidgetTester tester, PhoneParts start) async {
  final heard = <PhoneParts>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: _Held(start, heard)),
    ),
  );
  return heard;
}

String _chosen(WidgetTester tester) => tester
    .widgetList<CatchMenuRow<String>>(find.byType(CatchMenuRow<String>))
    .singleWhere((row) => row.item.selected)
    .item
    .label;

void main() {
  testWidgets('it keeps the number and the code apart', (tester) async {
    final heard = await _pump(tester, (dialCode: '+44', number: ''));
    expect(find.text('+44'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '7400 000-003');
    expect(heard, [(dialCode: '+44', number: '7400000003')]);
  });

  testWidgets('a picked country stays chosen when others share its code', (
    tester,
  ) async {
    final heard = await _pump(tester, (dialCode: '+91', number: '98'));
    await tester.tap(find.byType(CatchFieldCountryCodePicker));
    await pumpFeatureUi(tester);
    expect(_chosen(tester), 'India (+91)');
    await tester.enterText(
      find.descendant(
        of: find.byType(CatchSearchSheet<String>),
        matching: find.byType(TextField),
      ),
      'canada',
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Canada (+1)'));
    await pumpFeatureUi(tester);
    expect(heard, [(dialCode: '+1', number: '98')]);

    await tester.tap(find.byType(CatchFieldCountryCodePicker));
    await pumpFeatureUi(tester);
    expect(_chosen(tester), 'Canada (+1)');
  });

  test('every language the app speaks has its own country names', () {
    expect(
      countryNames.keys,
      containsAll(AppLocalizations.supportedLocales.map((l) => l.languageCode)),
    );
  });
}
