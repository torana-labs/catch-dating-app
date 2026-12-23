import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const name = 'Lantern Lane Supper Society';

  Future<void> pump(WidgetTester tester, double width) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: CatchRoot(
        size: CatchWindowSize.compact,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: CatchText(
              name,
              variant: CatchTextVariant.pageTitle,
              trailing: CatchIcon(CatchIcons.verified, label: 'Verified'),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('the trailing icon follows the last word at every width', (
    tester,
  ) async {
    for (var width = 330.0; width <= 700; width += 5) {
      await pump(tester, width);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.textContaining(name, findRichText: true),
      );
      Rect box(int from, int to) => paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: from, extentOffset: to),
          )
          .single
          .toRect();
      final letter = box(name.length - 1, name.length);
      // The space, then the icon.
      final icon = box(name.length + 1, name.length + 2);
      expect(icon.left, greaterThan(letter.right), reason: '$width');
      expect(
        icon.left - letter.right,
        lessThanOrEqualTo(letter.height),
        reason: '$width',
      );
      expect(icon.center.dy, greaterThan(letter.top), reason: '$width');
      expect(icon.center.dy, lessThan(letter.bottom), reason: '$width');
    }
  });

  testWidgets('a reader hears the text, then the icon', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, 320);
    expect(
      tester.getSemantics(find.byType(CatchText)).label,
      allOf(contains(name), contains('Verified')),
    );
    semantics.dispose();
  });
}
