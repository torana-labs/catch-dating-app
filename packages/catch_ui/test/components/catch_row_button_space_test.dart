import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A row button's tap target is taller than its face, and the row counts the
/// clear part as its own space. Larger text makes the face fill the target, so
/// then there is nothing left to count.
void main() {
  for (final textScale in [1.6, 2.0, 3.0]) {
    testWidgets(
      'a button under the words keeps the row\'s space at $textScale',
      (tester) async {
        const size = Size(390, 1200);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(textScale),
              ),
              child: CatchRoot(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: CatchIndexRow(
                    title: 'Link',
                    subtitle: 'Your public page',
                    onTap: null,
                    end: CatchRowEndAction(label: 'Copy', onPressed: () {}),
                  ),
                ),
              ),
            ),
          ),
        );
        final row = tester.getRect(find.byType(CatchIndexRow));
        final words = tester.getRect(find.text('Your public page'));
        final face = tester.getRect(
          find.byKey(const ValueKey('catch_button.face')),
        );
        expect(face.top, greaterThan(words.bottom), reason: 'under the words');
        expect(
          row.bottom - face.bottom,
          moreOrLessEquals(CatchSpacing.s3, epsilon: 0.01),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
