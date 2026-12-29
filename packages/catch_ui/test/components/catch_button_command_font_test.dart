import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('a section action keeps its platform font at scale $scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: CatchSection(
                title: 'Your focus',
                action: CatchSectionAction(
                  label: 'Change focus',
                  onPressed: () {},
                ),
                children: [const Text('Grow my audience')],
              ),
            ),
          ),
        ),
      );
      final command = find.widgetWithText(CatchButton, 'Change focus');
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: command, matching: find.byType(RichText)),
      );
      final expected = CatchTextStyles.sectionAction(tester.element(command));
      expect(paragraph.text.toPlainText(), 'Change focus');
      expect(paragraph.text.style?.fontFamily, expected.fontFamily);
      expect(
        paragraph.text.style?.fontFamily,
        isNot(startsWith('packages/catch_ui/')),
        reason: 'The kit package must not qualify a system font.',
      );
      expect(paragraph.text.style?.fontSize, expected.fontSize);
      expect(paragraph.text.style?.fontWeight, expected.fontWeight);
      expect(
        paragraph.text.style?.color,
        CatchTokens.of(tester.element(command)).ink,
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
