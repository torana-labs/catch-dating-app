import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('component responsive builder uses its local width', (
    tester,
  ) async {
    Widget subject(double width) => MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: CatchViewport.atWidth(
            breakpoint: 320,
            compactBuilder: (_) => const Text('compact'),
            expandedBuilder: (_) => const Text('expanded'),
          ),
        ),
      ),
    );

    await tester.pumpWidget(subject(319));
    expect(find.text('compact'), findsOneWidget);
    expect(find.text('expanded'), findsNothing);

    await tester.pumpWidget(subject(320));
    expect(find.text('expanded'), findsOneWidget);
    expect(find.text('compact'), findsNothing);
  });

  testWidgets('the box builder reports its local width and size class', (
    tester,
  ) async {
    late CatchWindowSize sizeClass;
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 420,
            child: CatchViewport.box(
              builder: (context, viewport) {
                sizeClass = viewport.sizeClass;
                return Text('${viewport.width.toInt()}');
              },
            ),
          ),
        ),
      ),
    );

    expect(sizeClass, CatchWindowSize.compact);
    expect(find.text('420'), findsOneWidget);
  });
}
