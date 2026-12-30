import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpPane(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 300,
          child: CatchPane(child: child),
        ),
      ),
    ),
  );

  testWidgets('a pane scrolls overflow across its full width', (tester) async {
    await pumpPane(
      tester,
      const SizedBox(key: Key('tall-content'), height: 600),
    );

    expect(tester.getSize(find.byKey(const Key('tall-content'))).width, 400);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    await tester.dragFrom(const Offset(200, 150), const Offset(0, -200));
    await tester.pump();
    expect(
      tester.getRect(find.byKey(const Key('tall-content'))).top,
      lessThan(0),
    );
  });

  testWidgets('a pane holds short content open, so it centers', (tester) async {
    await pumpPane(
      tester,
      const Align(child: SizedBox(key: Key('short'), height: 100)),
    );

    expect(tester.getRect(find.byKey(const Key('short'))).top, 100);
  });
}
