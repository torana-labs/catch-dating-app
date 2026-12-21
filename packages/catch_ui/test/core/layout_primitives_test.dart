import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('fractional max width preserves the smaller local limit', (
    tester,
  ) async {
    const childKey = Key('fractional-child');

    Future<void> pump(double laneWidth) => tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: laneWidth,
            child: const CatchFractionalViewport(
              fraction: 0.8,
              maxWidth: 300,
              child: SizedBox(key: childKey, width: 500, height: 20),
            ),
          ),
        ),
      ),
    );

    await pump(500);
    expect(tester.getSize(find.byKey(childKey)).width, 300);

    await pump(200);
    expect(tester.getSize(find.byKey(childKey)).width, 160);
  });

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

  testWidgets('scene viewport supplies bounded local geometry', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 500,
            height: 320,
            child: CatchViewport.scene(
              maxWidth: 360,
              builder: (context, viewport) =>
                  Text('${viewport.width.toInt()}x${viewport.height.toInt()}'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('360x320'), findsOneWidget);
  });

  testWidgets('scene viewport falls back only on unbounded axes', (
    tester,
  ) async {
    CatchViewportSceneData? measured;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(1200, 500),
            padding: EdgeInsets.only(top: 24, bottom: 16),
          ),
          child: UnconstrainedBox(
            child: CatchViewport.scene(
              maxWidth: 360,
              builder: (context, viewport) {
                measured = viewport;
                return const SizedBox(key: Key('unbounded-scene'));
              },
            ),
          ),
        ),
      ),
    );
    expect(measured?.width, 360);
    expect(measured?.height, 500);
    expect(measured?.mediaPadding, const EdgeInsets.only(top: 24, bottom: 16));
    expect(
      tester.getSize(find.byKey(const Key('unbounded-scene'))),
      const Size(360, 500),
    );
    expect(tester.takeException(), isNull);
  });
}
