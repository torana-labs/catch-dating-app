import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// The SDK Material the adapted picker asserts.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Material;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _field = ValueKey('field');

// Stands in for the third-party picker catch_platform adapts: it draws the
// look's chip when embedded, and its own text otherwise.
Widget _picker(BuildContext context, CatchFieldCountryCodePickerLook look) =>
    look.chip?.call('+91') ?? Text('India', style: look.textStyle);

Widget _host({
  bool embedded = true,
  bool enabled = true,
  void Function(CatchFieldCountryCodePickerLook look)? onLook,
}) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: CatchFieldCountryCodePicker(
        key: _field,
        searchHint: 'Search countries',
        enabled: enabled,
        embedded: embedded,
        pickerBuilder: (context, look) {
          onLook?.call(look);
          return _picker(context, look);
        },
      ),
    ),
  ),
);

void main() {
  testWidgets('embedded, the look draws the dial-code chip with a chevron', (
    tester,
  ) async {
    await tester.pumpWidget(_host());

    expect(find.text('+91'), findsOneWidget);
    expect(find.byIcon(CatchIcons.expand), findsOneWidget);
    expect(find.byType(CatchControlSurface), findsNothing);
    expect(
      tester.getSize(find.byKey(_field)).height,
      greaterThanOrEqualTo(CatchField.mdControlHeight),
    );
  });

  testWidgets('standing alone, the picker sits on a control surface a name '
      'wide, and the look has no chip', (tester) async {
    CatchFieldCountryCodePickerLook? look;
    await tester.pumpWidget(
      _host(embedded: false, onLook: (resolved) => look = resolved),
    );

    expect(look!.chip, isNull);
    expect(find.text('India'), findsOneWidget);
    expect(find.byType(CatchControlSurface), findsOneWidget);
    expect(
      tester.getSize(find.byKey(_field)).width,
      greaterThanOrEqualTo(CatchLayout.countryCodeSelectorWidth),
    );
  });

  testWidgets('the look carries the search line and the theme', (tester) async {
    CatchFieldCountryCodePickerLook? look;
    await tester.pumpWidget(_host(onLook: (resolved) => look = resolved));

    final t = CatchTokens.of(tester.element(find.byKey(_field)));
    expect(look!.searchDecoration.hintText, 'Search countries');
    expect(look!.dialogBackgroundColor, t.surface);
    expect(look!.textStyle.color, t.ink);
  });

  testWidgets('the picker gets the SDK Material ancestor it needs', (
    tester,
  ) async {
    await tester.pumpWidget(_host());

    expect(
      find.ancestor(
        of: find.text('+91'),
        matching: find.byType(legacy.Material),
      ),
      findsWidgets,
    );
  });

  testWidgets('disabled and embedded, the chip ignores taps', (tester) async {
    await tester.pumpWidget(_host(enabled: false));

    final ignoring = tester.widgetList<IgnorePointer>(
      find.ancestor(of: find.text('+91'), matching: find.byType(IgnorePointer)),
    );
    expect(ignoring.any((widget) => widget.ignoring), isTrue);
  });
}
