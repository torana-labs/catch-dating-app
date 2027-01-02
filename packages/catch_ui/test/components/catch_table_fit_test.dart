import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const labels = ['Played', 'Won', 'Points'];

  Future<void> pump(WidgetTester tester, double scale) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: CatchRoot(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 600,
              child: CatchTable(
                columns: [
                  const CatchTableColumn(
                    label: 'Name',
                    flex: 4,
                    variant: CatchTableColumnVariant.title,
                  ),
                  for (final label in labels)
                    CatchTableColumn(
                      label: label,
                      variant: CatchTableColumnVariant.number,
                    ),
                ],
                children: const [
                  CatchTableRow.cells(
                    cells: [
                      CatchTableCell.title('1. Loud Cardigans'),
                      CatchTableCell.number(41),
                      CatchTableCell.number(42),
                      CatchTableCell.number(43),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  double sizeOf(WidgetTester tester, String label) {
    final text = tester.renderObject<RenderParagraph>(find.text(label));
    expect(text.didExceedMaxLines, isFalse, reason: label);
    return text.textScaler.scale(text.text.style!.fontSize!);
  }

  testWidgets('labels at double text stay one size, over their figures', (
    tester,
  ) async {
    await pump(tester, 1);
    final usual = sizeOf(tester, 'Name');
    await pump(tester, 2);
    final name = sizeOf(tester, 'Name');
    expect(name, greaterThan(usual));
    for (final (index, label) in labels.indexed) {
      expect(
        sizeOf(tester, label),
        moreOrLessEquals(name, epsilon: 0.5),
        reason: label,
      );
      expect(
        tester.getTopRight(find.text(label)).dx,
        moreOrLessEquals(
          tester.getTopRight(find.text('${41 + index}')).dx,
          epsilon: 0.5,
        ),
      );
    }
  });
}
