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

  testWidgets('fill viewport scrolls overflow and keeps bounded width', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 300,
            child: CatchScrollView(
              maxContentWidth: 240,
              child: SizedBox(key: Key('tall-content'), height: 600),
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byKey(const Key('tall-content'))).width, 240);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  Future<void> pumpFill(WidgetTester tester, double fixedHeight) =>
      tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 300,
              child: CatchScrollView.fill(
                child: Column(
                  children: [
                    SizedBox(key: const Key('fixed'), height: fixedHeight),
                    const Spacer(),
                    const SizedBox(key: Key('pinned'), height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('fill pins the foot of short content to the viewport bottom', (
    tester,
  ) async {
    await pumpFill(tester, 100);
    expect(tester.getRect(find.byKey(const Key('pinned'))).bottom, 300);
  });

  testWidgets('fill scrolls content taller than the viewport', (tester) async {
    await pumpFill(tester, 500);
    expect(tester.getRect(find.byKey(const Key('pinned'))).top, 500);
    await tester.drag(find.byKey(const Key('fixed')), const Offset(0, -400));
    await tester.pump();
    expect(
      tester.getRect(find.byKey(const Key('pinned'))).bottom,
      moreOrLessEquals(300),
    );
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
