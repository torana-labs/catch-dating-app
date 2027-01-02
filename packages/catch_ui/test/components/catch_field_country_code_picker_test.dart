import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _field = ValueKey('field');
const _countries = [
  CatchSelectionMenuItem(value: 'IN', label: 'India (+91)'),
  CatchSelectionMenuItem(value: 'NP', label: 'Nepal (+977)'),
];

Widget _host({ValueChanged<String>? onChanged}) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: CatchFieldCountryCodePicker(
        key: _field,
        title: 'Country code',
        dialCode: '+91',
        country: 'IN',
        countries: _countries,
        onChanged: onChanged,
      ),
    ),
  ),
);

void main() {
  testWidgets('the chip shows the dial code and a chevron, as tall as the '
      'field', (tester) async {
    await tester.pumpWidget(_host(onChanged: (_) {}));

    final t = CatchTokens.of(tester.element(find.byKey(_field)));
    expect(tester.widget<Text>(find.text('+91')).style?.color, t.ink);
    expect(tester.widget<Icon>(find.byIcon(CatchIcons.expand)).color, t.ink);
    expect(
      tester.getSize(find.byKey(_field)).height,
      greaterThanOrEqualTo(CatchControlMetrics.mdMinHeight),
    );
  });

  testWidgets('the chip grows with the dial code at double text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_host(onChanged: (_) {}));
    final code = find.text('+91');
    final style = tester.widget<Text>(code).style!;
    expect(
      tester.getSize(code).height,
      greaterThanOrEqualTo(style.fontSize! * 2 * style.height!),
    );
  });

  testWidgets('a tap opens the list and reports the country picked', (
    tester,
  ) async {
    final picked = <String>[];
    await tester.pumpWidget(_host(onChanged: picked.add));
    await tester.tap(find.byKey(_field));
    await pumpUi(tester);
    expect(find.text('Country code'), findsOneWidget);
    await tester.tap(find.text('Nepal (+977)'));
    await pumpUi(tester);
    expect(picked, ['NP']);
  });

  testWidgets('picking the same country, or none, reports nothing', (
    tester,
  ) async {
    final picked = <String>[];
    await tester.pumpWidget(_host(onChanged: picked.add));
    await tester.tap(find.byKey(_field));
    await pumpUi(tester);
    await tester.tap(find.text('India (+91)'));
    await pumpUi(tester);
    expect(picked, isEmpty);
  });

  testWidgets('disabled, the chip mutes and opens nothing', (tester) async {
    await tester.pumpWidget(_host());
    final t = CatchTokens.of(tester.element(find.byKey(_field)));
    expect(tester.widget<Text>(find.text('+91')).style?.color, t.ink3);
    expect(tester.widget<Icon>(find.byIcon(CatchIcons.expand)).color, t.ink3);
    await tester.tap(find.byKey(_field));
    await pumpUi(tester);
    expect(find.byType(CatchSearchSheet<String>), findsNothing);
  });

  testWidgets('a screen reader hears one button with the country', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(onChanged: (_) {}));
    expect(
      tester.getSemantics(find.byKey(_field)),
      isSemantics(
        label: 'Country code',
        value: 'India (+91)',
        isButton: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
