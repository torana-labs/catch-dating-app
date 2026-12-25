import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a floating button is a pill with a shadow and no outline', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: Center(
            child: CatchButton.floating(
              icon: CatchIcons.list,
              label: 'List',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );

    final face = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(CatchButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = face.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(CatchRadius.pill));
    expect(decoration.boxShadow, CatchElevation.iconButtonFloat);
    expect(face.foregroundDecoration, isNull);
  });

  testWidgets('a floating label and its value keep to one line', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Center(
              child: SizedBox(
                width: 280,
                child: CatchButton.floating(
                  icon: CatchIcons.nearMe,
                  label: 'Distance',
                  value: 'Any',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    for (final text in ['Distance', 'Any']) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      );
      expect(boxes, hasLength(1), reason: text);
    }
    expect(tester.takeException(), isNull);
  });
}
