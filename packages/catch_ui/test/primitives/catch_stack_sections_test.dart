import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('stacked sections are spaced like the page around them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget pane(String name, double width) => SizedBox(
      width: width,
      child: CatchPane(
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [
            SizedBox(key: ValueKey('$name first'), height: 50),
            const SizedBox.shrink(),
            SizedBox(key: ValueKey('$name second'), height: 50),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CatchRoot(
          size: CatchWindowSize.expanded,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [pane('list', 360), pane('detail', 840)],
          ),
        ),
      ),
    );

    for (final (name, width, gap) in [
      ('list', 360.0, 28.0),
      ('detail', 840.0, 40.0),
    ]) {
      final first = tester.getRect(find.byKey(ValueKey('$name first')));
      final second = tester.getRect(find.byKey(ValueKey('$name second')));
      // The section between them draws nothing, so it leaves no gap behind.
      expect(second.top - first.bottom, gap, reason: name);
      expect(first.width, width, reason: name);
    }
  });
}
