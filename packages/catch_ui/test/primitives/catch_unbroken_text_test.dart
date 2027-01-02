import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a time, a date and a price never break at their space', (
    tester,
  ) async {
    for (final (words, pair) in const [
      ('Doors open 10:58 AM', '10:58 AM'),
      ('Come on 12 Dec', '12 Dec'),
      ('It costs NPR 400', 'NPR 400'),
    ]) {
      for (var width = 130.0; width < 260; width += 10) {
        await tester.pumpWidget(
          MaterialApp(
            home: CatchRoot(
              child: Center(
                child: SizedBox(width: width, child: CatchText(words)),
              ),
            ),
          ),
        );
        // It is found and read as it was written.
        expect(find.bySemanticsLabel(words), findsOneWidget);
        final drawn = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(words),
            matching: find.byType(RichText),
          ),
        );
        final start = words.indexOf(pair);
        expect(
          drawn.getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + pair.length),
          ),
          hasLength(1),
          reason: '$words at $width',
        );
      }
    }
  });
}
