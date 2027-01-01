import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _options = [
  CatchOption(value: 'list', label: 'List'),
  CatchOption(value: 'map', label: 'Map'),
];

/// The colours of the rings drawn now, in the order of the items.
List<Color> _rings(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.byKey(CatchPressSurface.overlayKey),
  ))
    if ((box.decoration as ShapeDecoration).shape case RoundedRectangleBorder(
      :final side,
    ) when side.style != BorderStyle.none)
      side.color,
];

void main() {
  final onKeyboard = TargetPlatformVariant.only(TargetPlatform.macOS);
  for (final (name, build) in [
    (
      'pages',
      (ValueChanged<String>? onChanged) => CatchPageTabBar<String>.pages(
        selected: 'list',
        options: _options,
        onChanged: onChanged,
      ),
    ),
    (
      'filled segmented',
      (ValueChanged<String>? onChanged) => CatchPageTabBar<String>.segmented(
        selected: 'list',
        options: _options,
        onChanged: onChanged,
      ),
    ),
    (
      'scrolling segmented',
      (ValueChanged<String>? onChanged) => CatchPageTabBar<String>.segmented(
        selected: 'list',
        options: _options,
        fill: false,
        onChanged: onChanged,
      ),
    ),
  ]) {
    Future<void> pump(
      WidgetTester tester,
      ValueChanged<String>? onChanged,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            size: CatchWindowSize.compact,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 350, child: build(onChanged)),
            ),
          ),
        ),
      );
      await pumpUi(tester);
    }

    testWidgets('$name: Tab shows where it is, Enter and Space choose', (
      tester,
    ) async {
      final chosen = <String>[];
      await pump(tester, chosen.add);
      expect(_rings(tester), isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await pumpUi(tester);
      final t = CatchTokens.of(tester.element(find.text('List')));
      expect(_rings(tester), [name == 'pages' ? t.ink : t.onPrimary]);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await pumpUi(tester);
      expect(_rings(tester), [t.ink]);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(chosen, ['map', 'map']);

      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Map')),
        isSemantics(
          label: 'Map',
          isButton: true,
          isSelected: false,
          isFocused: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    }, variant: onKeyboard);

    testWidgets('$name: a control that is off takes no focus', (tester) async {
      await pump(tester, null);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await pumpUi(tester);
      expect(_rings(tester), isEmpty);
    }, variant: onKeyboard);
  }
}
