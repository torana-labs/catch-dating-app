import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The page's width on a 390 phone.
const _phone = 350.0;

Future<void> _pump(
  WidgetTester tester,
  List<Widget> tiles, {
  double width = _phone,
  double textScale = 1,
  CatchRegister register = CatchRegister.app,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: CatchRoot(
        register: register,
        size: width == _phone
            ? CatchWindowSize.compact
            : CatchWindowSize.expanded,
        child: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: CatchMetricSection(children: tiles),
            ),
          ),
        ),
      ),
    ),
  ),
);

List<Widget> _tiles(int count) => [
  for (var index = 0; index < count; index += 1)
    CatchMetricTile.stat(label: 'Label $index', value: '$index'),
];

/// How many tiles stand on each line, from the top.
List<int> _perLine(WidgetTester tester) {
  final lines = <double, int>{};
  for (final tile in find.byType(CatchMetricTile).evaluate()) {
    final top = tester.getTopLeft(find.byWidget(tile.widget)).dy;
    lines[top] = (lines[top] ?? 0) + 1;
  }
  return [for (final top in lines.keys.toList()..sort()) lines[top]!];
}

void main() {
  const phone = {
    0: <int>[],
    1: [1],
    2: [2],
    3: [3],
    4: [2, 2],
    5: [2, 3],
    6: [3, 3],
    7: [2, 2, 3],
    8: [2, 3, 3],
  };
  for (final MapEntry(key: count, value: lines) in phone.entries) {
    testWidgets('$count on a phone', (tester) async {
      await _pump(tester, _tiles(count));
      expect(_perLine(tester), lines);
    });
  }

  for (final inner in [false, true]) {
    testWidgets('numbers stand level whatever their labels take, '
        'in a card: $inner', (tester) async {
      Widget line({required String longLabel, String? note}) => IntrinsicHeight(
        child: CatchMetricSection(
          children: [
            CatchMetricTile.stat(label: longLabel, value: '12'),
            CatchMetricTile.stat(label: 'Came', value: '34', note: note),
            const CatchMetricTile.stat(label: 'Left', value: '56'),
          ],
        ),
      );
      Future<void> pump(Widget line) => tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            size: CatchWindowSize.compact,
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: _phone,
                  child: inner ? CatchSurface(child: line) : line,
                ),
              ),
            ),
          ),
        ),
      );
      Set<double> tops() => {
        for (final value in ['12', '34', '56'])
          tester.getTopLeft(find.text(value)).dy,
      };

      await pump(line(longLabel: 'Booked'));
      expect(tops(), hasLength(1));
      final before = tops().single;
      await pump(line(longLabel: 'Booked a place and paid', note: 'Up 18%'));
      expect(tops(), hasLength(1));
      expect(tops().single, greaterThan(before));
      // A shorter label gives its room back.
      await pump(line(longLabel: 'Booked'));
      expect(tops(), {before});
    });
  }

  testWidgets('each line fills the width in equal shares', (tester) async {
    await _pump(tester, _tiles(5));
    final widths = [
      for (final tile in find.byType(CatchMetricTile).evaluate())
        tile.size!.width,
    ];
    expect(widths.take(2), everyElement(closeTo((_phone - 12) / 2, 0.01)));
    expect(widths.skip(2), everyElement(closeTo((_phone - 24) / 3, 0.01)));
  });

  testWidgets('a wide window gives each tile more room', (tester) async {
    await _pump(tester, _tiles(4), width: 500);
    expect(_perLine(tester), [2, 2]);
    await _pump(tester, _tiles(4), width: 900);
    expect(_perLine(tester), [4]);
  });

  testWidgets('three that do not fit side by side take a line each', (
    tester,
  ) async {
    await _pump(tester, _tiles(3), width: 280);
    expect(_perLine(tester), [1, 1, 1]);
  });

  testWidgets('large text on a phone gives each tile a line', (tester) async {
    await _pump(tester, _tiles(4), textScale: 2);
    expect(_perLine(tester), [1, 1, 1, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a line keeps one height, read from the top', (tester) async {
    await _pump(tester, [
      const CatchMetricTile.stat(
        label: 'Guests who picked someone at the end of the night',
        value: '40%',
        note: 'of the guests who came to the event',
      ),
      CatchMetricTile.stat(label: 'Came', value: '26', onPress: () {}),
    ]);
    final heights = {
      for (final tile in find.byType(CatchMetricTile).evaluate())
        tile.size!.height.roundToDouble(),
    };
    expect(heights, hasLength(1));
    expect(heights.single, greaterThan(CatchMetricTile.statMinHeight));
    expect(
      tester.getTopLeft(find.text('Came')).dy,
      closeTo(
        tester.getTopLeft(find.textContaining('Guests who picked')).dy,
        0.01,
      ),
    );
  });

  testWidgets('in the Host app a line is no taller than its tiles need', (
    tester,
  ) async {
    double height() => tester.getSize(find.byType(CatchMetricSection)).height;
    final tiles = [
      CatchMetricTile.stat(label: 'Came', value: '26', onPress: () {}),
      const CatchMetricTile.stat(label: 'No-shows', value: '2'),
    ];
    await _pump(tester, tiles);
    expect(height(), CatchMetricTile.statMinHeight);
    await _pump(tester, tiles, register: CatchRegister.quiet);
    final value = tester.getRect(find.text('26'));
    final line = tester.getRect(find.byType(CatchMetricSection));
    expect(
      line.bottom - value.bottom,
      closeTo(CatchSurfacePadding.md.extent, 0.01),
    );
    expect(
      tester.getTopLeft(find.text('Came')).dy,
      tester.getTopLeft(find.text('No-shows')).dy,
    );
  });

  testWidgets('a line follows a tile whose note arrives later', (tester) async {
    double height() => tester.getSize(find.byType(CatchMetricSection)).height;
    List<Widget> tiles(String? note) => [
      CatchMetricTile.stat(label: 'Came', value: '26', note: note),
      CatchMetricTile.stat(label: 'No-shows', value: '2', onPress: () {}),
    ];
    const note = 'More than any other Tuesday since the club began last year';
    await _pump(tester, tiles(null));
    final before = height();
    await _pump(tester, tiles(note));
    expect(height(), greaterThan(before));
    expect(
      tester.getBottomLeft(find.text(note)).dy,
      lessThan(tester.getBottomLeft(find.byType(CatchMetricSection)).dy),
    );
    await _pump(tester, tiles(null));
    expect(height(), closeTo(before, 0.01));
  });

  testWidgets('it says how tall and wide it wants to be', (tester) async {
    await _pump(tester, _tiles(5));
    final grid = tester.renderObject<RenderBox>(
      find.byType(CatchMetricSection),
    );
    expect(grid.getMinIntrinsicHeight(_phone), grid.size.height);
    expect(grid.getMaxIntrinsicHeight(_phone), grid.size.height);
    final tile = tester.renderObject<RenderBox>(
      find.byWidgetPredicate(
        (widget) => widget is CatchMetricTile && widget.label == 'Label 0',
      ),
    );
    final widest = tile.getMaxIntrinsicWidth(double.infinity);
    expect(
      grid.getMaxIntrinsicWidth(double.infinity),
      greaterThanOrEqualTo(widest * 5 + 12 * 4),
    );
    expect(grid.getMinIntrinsicWidth(double.infinity), greaterThan(0));
  });

  testWidgets('a number in a card is an inner box, and a tile on the page', (
    tester,
  ) async {
    final tiles = _tiles(3);
    await _pump(tester, tiles);
    final onPage = tester.getSize(find.byWidget(tiles.first));
    await _pump(tester, [
      CatchSurface(
        block: CatchSurfaceBlock.spotlight,
        child: CatchMetricSection(children: tiles),
      ),
    ]);
    expect(_perLine(tester), [3]);
    final inCard = tester.getSize(find.byWidget(tiles.first));
    expect(inCard.height, lessThan(onPage.height));
    final boxes = tester.widgetList<CatchPaintSurface>(
      find.descendant(
        of: find.byWidget(tiles.first),
        matching: find.byType(CatchPaintSurface),
      ),
    );
    expect(boxes.map((box) => box.radius), contains(CatchRadius.md));
    // The label stands over its number in both.
    expect(
      tester.getTopLeft(find.text('Label 0')).dy,
      lessThan(tester.getTopLeft(find.text('0')).dy),
    );
  });
}
