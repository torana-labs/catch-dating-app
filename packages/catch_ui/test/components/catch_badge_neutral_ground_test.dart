import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

// The neutral badge shows by a pale fill that differs from its ground, with
// no outline, and takes the format ink on a format colour.
void main() {
  final badge = find.byType(CatchBadge);

  BoxDecoration decoration(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(
        find.descendant(of: badge, matching: find.byType(DecoratedBox)),
      )
      .map((box) => box.decoration)
      .whereType<BoxDecoration>()
      .firstWhere((box) => box.color != null);

  Color? label(WidgetTester tester) => tester
      .renderObject<RenderParagraph>(
        find.descendant(of: badge, matching: find.byType(RichText)),
      )
      .text
      .style
      ?.color;

  Future<void> pumpOn(
    WidgetTester tester, {
    required CatchGround ground,
    required bool dark,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? CatchTheme.dark : CatchTheme.light,
        home: Scaffold(
          body: Center(
            child: CatchRootScope(
              data: CatchRootScopeData(
                theme: dark ? CatchThemeMode.night : CatchThemeMode.day,
                sizeClass: CatchWindowSize.compact,
                ground: ground,
              ),
              child: const CatchBadge(label: '45 days to go'),
            ),
          ),
        ),
      ),
    );
    await pumpUi(tester);
  }

  for (final dark in [false, true]) {
    final t = dark ? CatchTokens.dark : CatchTokens.light;
    final wash = CatchTokens.editorialWhite.withValues(
      alpha: GeneratedCatchOpacityTokens.onColour,
    );
    final expected = <CatchGround, (Color, Color)>{
      CatchGround.ground: (t.tile, t.ink2),
      CatchGround.nested: (t.tile, t.ink2),
      CatchGround.night: (t.tile, t.ink2),
      CatchGround.tile: (t.nested, t.ink2),
      CatchGround.nightTile: (t.nested, t.ink2),
      CatchGround.colour: (wash, t.onFormat),
    };
    for (final entry in expected.entries) {
      testWidgets(
        '${dark ? 'dark' : 'light'} ${entry.key.name}: fill and label',
        (tester) async {
          await pumpOn(tester, ground: entry.key, dark: dark);
          final box = decoration(tester);
          expect(box.color, entry.value.$1);
          expect(label(tester), entry.value.$2);
          final border = box.border;
          if (border is Border) {
            expect(border.top.color, Colors.transparent);
          }
        },
      );
    }
  }
}
