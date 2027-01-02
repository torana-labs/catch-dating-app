import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child, {required double width}) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: child),
    ),
  ),
);

void main() {
  testWidgets('scrolls on narrow screens and names the list', (tester) async {
    await tester.pumpWidget(
      host(
        const CatchRail(
          label: 'More from Moonmoth',
          itemWidth: 200,
          children: [Text('Run'), Text('Supper'), Text('Trivia')],
        ),
        width: 390,
      ),
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.bySemanticsLabel('More from Moonmoth'), findsOneWidget);
    expect(tester.getSize(find.text('Run')).width, lessThanOrEqualTo(200));
  });

  testWidgets('wraps on desktops unless told never to', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget rail(CatchRailMode wrap) => host(
      CatchRail(
        label: 'Formats',
        wrap: wrap,
        children: const [Text('Runs'), Text('Dinners')],
      ),
      width: 1000,
    );
    await tester.pumpWidget(rail(CatchRailMode.auto));
    expect(find.byType(Wrap), findsOneWidget);
    await tester.pumpWidget(rail(CatchRailMode.never));
    expect(find.byType(Wrap), findsNothing);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('wrapped cards fill their row', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        CatchRail(
          label: 'Near you',
          itemWidth: 280,
          wrap: CatchRailMode.always,
          children: [
            for (var index = 0; index < 5; index += 1)
              SizedBox(key: ValueKey<int>(index), height: 80),
          ],
        ),
        width: 1000,
      ),
    );

    Rect item(int index) => tester.getRect(find.byKey(ValueKey<int>(index)));
    final rail = tester.getRect(find.byType(CatchRail));
    expect(item(0).left, rail.left);
    expect(item(2).right, moreOrLessEquals(rail.right));
    expect(item(2).top, item(0).top);
    expect(item(3).top, greaterThan(item(0).bottom));
    expect(item(4).width, item(0).width);
  });

  group('the edge', () {
    Future<Rect> pump(
      WidgetTester tester,
      Widget Function(Widget) place,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            child: CatchScreen(
              body: CatchPageBody.screen(
                children: [
                  place(
                    CatchRail(
                      label: 'Near you',
                      itemWidth: 200,
                      children: [
                        for (var index = 0; index < 4; index += 1)
                          SizedBox(key: ValueKey<int>(index), height: 80),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.getRect(
        find.descendant(
          of: find.byType(CatchRail),
          matching: find.byType(SingleChildScrollView),
        ),
      );
    }

    double left(WidgetTester tester, int index) =>
        tester.getTopLeft(find.byKey(ValueKey<int>(index))).dx;

    testWidgets('a rail on a page runs to both edges of the screen', (
      tester,
    ) async {
      final view = await pump(tester, (rail) => rail);
      expect((view.left, view.right), (0, 390));
      // The first item starts where the page's text does, and the last ends
      // as far from the other edge.
      expect(left(tester, 0), 20);
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(CatchRail),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pump();
      expect(left(tester, 3) + 200, 370);
      expect(tester.getSize(find.byType(CatchRail)).height, 80);
    });

    testWidgets('a rail in a box stays in it', (tester) async {
      final view = await pump(tester, (rail) => CatchSurface(child: rail));
      final box = tester.getRect(find.byType(CatchSurface));
      expect(view.left, greaterThanOrEqualTo(box.left));
      expect(view.right, lessThanOrEqualTo(box.right));
    });

    testWidgets('a rail among the rows of a section reaches the sides of '
        'its box', (tester) async {
      final view = await pump(
        tester,
        (rail) => CatchSection(title: 'Photos', children: [rail]),
      );
      final box = tester.getRect(find.byType(CatchSurface));
      expect((view.left, view.right), (box.left, box.right));
      expect(left(tester, 0), box.left + 16);
    });
  });
}
