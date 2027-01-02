import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The page sets the space between its sections, and no caller can.
void main() {
  Key section(int index) => ValueKey<int>(index);
  Widget box(int index, {double height = 40}) =>
      SizedBox(key: section(index), height: height);

  Future<void> pump(
    WidgetTester tester,
    CatchPageBody body, {
    double width = 390,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: CatchRoot(child: SingleChildScrollView(child: body)),
      ),
    );
  }

  double gap(WidgetTester tester, int above, int below) =>
      tester.getRect(find.byKey(section(below))).top -
      tester.getRect(find.byKey(section(above))).bottom;

  testWidgets('sections are 28 apart on a phone and 40 on a wider window', (
    tester,
  ) async {
    final body = CatchPageBody.sections([box(0), box(1), box(2)]);
    await pump(tester, body);
    expect(gap(tester, 0, 1), 28);
    expect(gap(tester, 1, 2), 28);
    expect(
      tester.getSize(find.byKey(section(0))).width,
      390 - CatchSpacing.screenPx * 2,
    );
    await pump(tester, body, width: 1200);
    expect(gap(tester, 0, 1), 40);
  });

  testWidgets('a section that draws nothing leaves no gap, wherever it is', (
    tester,
  ) async {
    await pump(
      tester,
      CatchPageBody.sections([
        const SizedBox.shrink(),
        box(0),
        box(9, height: 0),
        const SizedBox.shrink(),
        box(1),
        const SizedBox.shrink(),
      ]),
    );
    expect(gap(tester, 0, 1), 28);
    final body = tester.getRect(find.byType(CatchPageBody));
    expect(
      tester.getRect(find.byKey(section(0))).top - body.top,
      CatchSpacing.screenPt,
    );
    expect(
      body.bottom - tester.getRect(find.byKey(section(1))).bottom,
      CatchSpacing.screenPb,
    );
  });

  testWidgets('a section can fill in later and takes its gap then', (
    tester,
  ) async {
    CatchPageBody body({required double height}) =>
        CatchPageBody.sections([box(0), box(1, height: height), box(2)]);
    await pump(tester, body(height: 0));
    expect(gap(tester, 0, 2), 28);
    await pump(tester, body(height: 60));
    expect(gap(tester, 0, 1), 28);
    expect(gap(tester, 1, 2), 28);
  });

  testWidgets('the aside stands beside the sections once there is room', (
    tester,
  ) async {
    final body = CatchPageBody.sections(
      [box(0), box(1)],
      aside: [box(2), box(3)],
    );
    await pump(tester, body);
    expect(gap(tester, 1, 2), 28);
    expect(gap(tester, 2, 3), 28);

    // The page's width decides, whatever its margins leave.
    await pump(tester, body, width: 959);
    expect(gap(tester, 1, 2), 40);
    await pump(tester, body, width: 960);
    final first = tester.getRect(find.byKey(section(0)));
    final beside = tester.getRect(find.byKey(section(2)));
    expect(beside.top, first.top);
    expect(beside.left, greaterThan(first.right));
    expect(gap(tester, 0, 1), 28);
    expect(gap(tester, 2, 3), 28);
  });

  testWidgets('a page may list another order for where there is no aside', (
    tester,
  ) async {
    final body = CatchPageBody.sections(
      [box(0), box(1)],
      aside: [box(2), box(3)],
      stacked: [box(0), box(2), box(1)],
    );
    await pump(tester, body, width: 959);
    expect(gap(tester, 0, 2), 40);
    expect(gap(tester, 2, 1), 40);
    expect(find.byKey(section(3)), findsNothing);
    await pump(tester, body, width: 960);
    expect(gap(tester, 0, 1), 28);
    expect(gap(tester, 2, 3), 28);
    expect(
      tester.getRect(find.byKey(section(2))).left,
      greaterThan(tester.getRect(find.byKey(section(0))).right),
    );
  });

  testWidgets('a reading page keeps its lane on a wide window', (tester) async {
    await pump(
      tester,
      CatchPageBody.sections([box(0)], lane: CatchPageBodySize.reading),
      width: 1280,
    );
    expect(tester.getSize(find.byKey(section(0))).width, 600);
  });
}
