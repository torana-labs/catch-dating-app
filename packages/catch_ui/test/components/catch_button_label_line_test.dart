import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The test font draws every letter as wide as it is tall, so a large button is
// 14 for each letter of its label and 20 of padding on each side, or 12 where
// it fills a width that leaves no more.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required double width,
  double scale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: CatchRoot(
        size: CatchWindowSize.compact,
        child: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  ),
);

CatchButton _button(String label, {bool loading = false}) => CatchButton(
  label: label,
  variant: CatchButtonVariant.secondary,
  status: loading ? CatchButtonStatus.loading : CatchButtonStatus.idle,
  fullWidth: true,
  onPressed: () {},
);

/// How large the label is drawn against its text style.
double _drawnScale(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
  return paragraph.getTransformTo(null).getMaxScaleOnAxis();
}

int _lines(WidgetTester tester, String label) => tester
    .renderObject<RenderParagraph>(find.text(label))
    .getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: label.length),
    )
    .map((box) => box.top)
    .toSet()
    .length;

void main() {
  for (final loading in [false, true]) {
    testWidgets('a label too long for its button takes a second line at full '
        'size${loading ? ' while it loads' : ''}', (tester) async {
      const label = 'How to get help with this booking';
      await _pump(tester, _button(label, loading: loading), width: 360);

      expect(_lines(tester, label), 2);
      expect(_drawnScale(tester, label), 1);
      expect(tester.getSize(find.byType(CatchButton)).height, greaterThan(48));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('enlarged text gives back size only to keep a word whole', (
    tester,
  ) async {
    await _pump(tester, _button('Continue'), width: 200, scale: 2);

    final label = tester.renderObject<RenderParagraph>(find.text('Continue'));
    expect(_lines(tester, 'Continue'), 1);
    expect(_drawnScale(tester, 'Continue'), 1);
    expect(label.textScaler.scale(15), inExclusiveRange(15, 30));
    expect(tester.takeException(), isNull);
  });

  for (final (width, sideBySide) in [(448.0, true), (447.0, false)]) {
    testWidgets('two buttons in $width are '
        '${sideBySide ? 'side by side' : 'stacked'}', (tester) async {
      const labels = ['Copy link', 'WhatsApp group'];
      await _pump(
        tester,
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          equal: true,
          children: [for (final label in labels) _button(label)],
        ),
        width: width,
      );

      final rects = [
        for (final label in labels)
          tester.getRect(find.widgetWithText(CatchButton, label)),
      ];
      expect(rects.first.top == rects.last.top, sideBySide);
      expect(rects.first.width, rects.last.width);
      expect(rects.first.width, sideBySide ? (width - 8) / 2 : width);
      for (final label in labels) {
        expect(_lines(tester, label), 1);
        expect(_drawnScale(tester, label), 1);
      }
    });
  }

  for (final (next, width, short) in [
    ('Next: Rotate', 640.0, 14 * 5 + 40),
    // The long one gives up its side space first, then the short one.
    ('Next: Rotate', 310.0, 14 * 5 + 40),
    ('Next: Rotate', 300.0, 14 * 5 + 30),
    ('Next: Rotate', 294.0, 14 * 5 + 24),
    ('Next: Rotate', 293.0, null),
    ('Next: Snacks and questions in the lobby', 672.0, 14 * 5 + 24),
    ('Next: Snacks and questions in the lobby', 671.0, null),
  ]) {
    final sideBySide = short != null;
    testWidgets('a short button beside "$next" in $width is '
        '${sideBySide ? 'on its line' : 'above it'}', (tester) async {
      await _pump(
        tester,
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          railWidth: CatchStackSize.fit,
          railSide: CatchStackPlacement.start,
          children: [_button('Pause'), _button(next)],
        ),
        width: width,
      );

      final pause = tester.getRect(find.widgetWithText(CatchButton, 'Pause'));
      final main = tester.getRect(find.widgetWithText(CatchButton, next));
      expect(pause.top == main.top, sideBySide);
      expect(main.right - pause.left, width);
      expect(pause.width, short ?? width);
      expect(_lines(tester, 'Pause'), 1);
      expect(_lines(tester, next), 1);
    });
  }

  testWidgets(
    'a button alone uses the same side space before its label wraps',
    (tester) async {
      const label = 'How to get help';
      await _pump(tester, _button(label), width: 14 * 15 + 24);
      expect(_lines(tester, label), 1);
      await _pump(tester, _button(label), width: 14 * 15 + 23);
      expect(_lines(tester, label), 2);
    },
  );
}
