import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';

void main() {
  // The test font's square letters are about twice as wide as any label.
  setUpAll(loadCatchTestFonts);

  testWidgets('a small phone with large text shows every day and value whole', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      const MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: Center(
            child: SizedBox(
              width: 288,
              child: CatchBarIndicator.chart(
                label: 'Bookings each week',
                bars: [
                  CatchBarIndicatorBar(label: '29 Sep', value: 1580),
                  CatchBarIndicatorBar(label: '6 Oct', value: 64),
                  CatchBarIndicatorBar(label: '13 Oct', value: 125000),
                  CatchBarIndicatorBar(label: '20 Oct', value: 82),
                  CatchBarIndicatorBar(label: '27 Oct', value: 37),
                  CatchBarIndicatorBar(label: '3 Nov', value: 8, partial: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    for (final text in ['29 Sep', '13 Oct', '27 Oct', '1580', '125000']) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: '$text is cut');
      expect(
        paragraph.getMinIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(paragraph.size.width + 0.5),
        reason: 'a word of $text is broken',
      );
    }
  });

  testWidgets('a bar shows its written value, or the number without one', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody(
              child: CatchBarIndicator.chart(
                label: 'Sales by month',
                bars: [
                  CatchBarIndicatorBar(
                    label: 'Nov',
                    value: 61000000,
                    valueLabel: '₹6.1L',
                  ),
                  CatchBarIndicatorBar(label: 'Dec', value: 37),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('₹6.1L'), findsOneWidget);
    expect(find.text('61000000'), findsNothing);
    expect(find.text('37'), findsOneWidget);
  });
}
