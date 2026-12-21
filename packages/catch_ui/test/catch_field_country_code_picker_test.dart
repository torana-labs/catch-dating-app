import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// The SDK Material the adapted picker asserts.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Material;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _field = ValueKey('field');

// Stands in for the third-party picker catch_platform adapts: it draws the
// look's closed state for the chosen country.
Widget _picker(BuildContext context, CatchFieldCountryCodePickerLook look) =>
    look.closed(dialCode: '+91');

Color? _textColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

Color? _chevronColor(WidgetTester tester) =>
    tester.widget<Icon>(find.byIcon(CatchIcons.expand)).color;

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
      'wide, with the dial code and the same chevron', (tester) async {
    await tester.pumpWidget(_host(embedded: false));

    expect(find.text('+91'), findsOneWidget);
    expect(find.byIcon(CatchIcons.expand), findsOneWidget);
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

  testWidgets('enabled, the closed state draws in ink', (tester) async {
    for (final embedded in [true, false]) {
      await tester.pumpWidget(_host(embedded: embedded));

      final t = CatchTokens.of(tester.element(find.byKey(_field)));
      expect(_textColor(tester, '+91'), t.ink, reason: 'embedded: $embedded');
      expect(_chevronColor(tester), t.ink, reason: 'embedded: $embedded');
    }
  });

  testWidgets('disabled, the closed state ignores taps and mutes its text and '
      'chevron, embedded or standing alone', (tester) async {
    for (final embedded in [true, false]) {
      CatchFieldCountryCodePickerLook? look;
      await tester.pumpWidget(
        _host(
          embedded: embedded,
          enabled: false,
          onLook: (resolved) => look = resolved,
        ),
      );

      final t = CatchTokens.of(tester.element(find.byKey(_field)));
      final reason = 'embedded: $embedded';
      expect(_textColor(tester, '+91'), t.ink3, reason: reason);
      expect(_chevronColor(tester), t.ink3, reason: reason);
      expect(look!.textStyle.color, t.ink3, reason: reason);
      // The open list keeps its own ink: only the closed state mutes.
      expect(look!.dialogTextStyle.color, t.ink, reason: reason);

      final ignoring = tester.widgetList<IgnorePointer>(
        find.ancestor(
          of: find.text('+91'),
          matching: find.byType(IgnorePointer),
        ),
      );
      expect(ignoring.any((widget) => widget.ignoring), isTrue, reason: reason);
    }
  });
}
