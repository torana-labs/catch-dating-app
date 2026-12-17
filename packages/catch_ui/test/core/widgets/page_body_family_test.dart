import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('nested page insets accumulate and preserve explicit policy', (
    tester,
  ) async {
    EdgeInsets? outsets;
    CatchDividedFieldInteractionScopeMode? interaction;
    final reader = Builder(
      builder: (context) {
        outsets = CatchFieldInteractionPlaneScope.outsetsOf(context);
        interaction = CatchDividedFieldInteractionScope.interactionOf(context);
        return const SizedBox();
      },
    );
    Future<void> pump(
      TextDirection direction,
      double start,
    ) => tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: CatchFieldInteractionPlaneScope(
            outsets: const EdgeInsets.only(left: 4, right: 6),
            child: CatchDividedFieldInteractionScope(
              interaction: CatchDividedFieldInteractionScopeMode.roundedTile,
              child: CatchPageBody(
                padding: EdgeInsetsDirectional.only(start: start, end: 17),
                child: CatchPageBody.formStep(
                  padding: const EdgeInsetsDirectional.only(start: 3, end: 5),
                  child: reader,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await pump(TextDirection.rtl, 11);
    expect(outsets, const EdgeInsets.only(left: 26, right: 20));
    expect(interaction, CatchDividedFieldInteractionScopeMode.roundedTile);
    await pump(TextDirection.ltr, 11);
    expect(outsets, const EdgeInsets.only(left: 18, right: 28));
    await pump(TextDirection.ltr, 21);
    expect(outsets, const EdgeInsets.only(left: 28, right: 28));
    expect(interaction, CatchDividedFieldInteractionScopeMode.roundedTile);
  });

  testWidgets(
    'page geometry supplies a default only without inherited policy',
    (tester) async {
      CatchDividedFieldInteractionScopeMode? interaction;
      await tester.pumpWidget(
        MaterialApp(
          home: CatchPageBody(
            child: Builder(
              builder: (context) {
                interaction = CatchDividedFieldInteractionScope.interactionOf(
                  context,
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(interaction, CatchDividedFieldInteractionScopeMode.fullBleed);
    },
  );

  testWidgets(
    'screen variant changes scroll ownership without losing content',
    (tester) async {
      final key = GlobalKey();
      const childKey = ValueKey('retained-body-child');
      Future<void> pump(CatchPageBodyVariant variant) => tester.pumpWidget(
        MaterialApp(
          home: CatchPageBody.screen(
            key: key,
            variant: variant,
            child: const SizedBox(key: childKey, height: 200),
          ),
        ),
      );
      await pump(CatchPageBodyVariant.scrolling);
      final element = tester.element(find.byKey(key));
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byKey(childKey), findsOneWidget);
      await pump(CatchPageBodyVariant.fixed);
      expect(tester.element(find.byKey(key)), same(element));
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byKey(childKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('screen gutters and lane', () {
    const contentKey = ValueKey('screen-body-content');

    Future<Rect> contentRect(
      WidgetTester tester, {
      required double width,
      CatchPageBodySize lane = CatchPageBodySize.full,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            child: CatchPageBody.screen(
              lane: lane,
              variant: CatchPageBodyVariant.fixed,
              child: const SizedBox(key: contentKey, height: 40),
            ),
          ),
        ),
      );
      return tester.getRect(find.byKey(contentKey));
    }

    testWidgets('gutters follow the size class: 20, 32 and 48', (tester) async {
      expect((await contentRect(tester, width: 375)).left, 20);
      expect((await contentRect(tester, width: 768)).left, 32);
      final expanded = await contentRect(tester, width: 1440);
      expect(expanded.left, 48);
      expect(expanded.right, 1440 - 48);
    });

    testWidgets('without a lane the content fills the gutters', (tester) async {
      final rect = await contentRect(tester, width: 1440);
      expect(rect.width, 1440 - 2 * 48);
    });

    testWidgets('the lane caps the content at 600 and centres it', (
      tester,
    ) async {
      final wide = await contentRect(
        tester,
        width: 1440,
        lane: CatchPageBodySize.reading,
      );
      expect(wide.width, 600);
      expect(wide.center.dx, 720);
      final compact = await contentRect(
        tester,
        width: 375,
        lane: CatchPageBodySize.reading,
      );
      expect(compact.left, 20);
      expect(compact.width, 375 - 2 * 20);
    });
  });
}
