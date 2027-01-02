import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// One body for a page's data: whichever state it is in, and only that one.
void main() {
  final taps = <String>[];
  setUp(taps.clear);

  Widget section(String title, List<String> rows) => CatchSection(
    key: ValueKey<String>(title),
    title: title,
    children: [
      for (final row in rows)
        CatchIndexRow(
          title: row,
          onTap: () => taps.add(row),
          end: const CatchRowEnd.opens(),
        ),
    ],
  );

  Future<void> pump(
    WidgetTester tester,
    CatchData<List<String>> data, {
    bool header = false,
    double width = 390,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: CatchRoot(
          child: CatchScreen(
            body: CatchDataBody<List<String>>(
              data: data,
              sample: const ['One', 'Two'],
              header: header
                  ? CatchButton(
                      label: 'This month',
                      onPressed: () => taps.add('header'),
                    )
                  : null,
              sectionsBuilder: (rows) => [section('Guests', rows)],
              asideBuilder: (rows) => [section('Later', rows)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Rect of(WidgetTester tester, String key) =>
      tester.getRect(find.byKey(ValueKey<String>(key)));

  const failed = CatchData<List<String>>.failed(
    CatchErrorState(title: 'It didn’t load', message: 'Try again soon.'),
  );
  const empty = CatchData<List<String>>.empty(
    CatchEmptyState(title: 'No guests yet'),
  );

  testWidgets('loading stands exactly where the page will', (tester) async {
    await pump(tester, const CatchData.loading());
    final loading = [of(tester, 'Guests'), of(tester, 'Later')];
    expect(find.byType(CatchSkeleton), findsNWidgets(2));
    await pump(tester, const CatchData.ready(['Asha', 'Kabir']));
    expect(find.byType(CatchSkeleton), findsNothing);
    expect([of(tester, 'Guests'), of(tester, 'Later')], loading);
  });

  testWidgets('loading takes no tap and is not read aloud', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, const CatchData.loading());
    await tester.tapAt(
      tester.getCenter(
        find.descendant(
          of: find.byKey(const ValueKey<String>('Guests')),
          matching: find.text('One'),
        ),
      ),
    );
    expect(taps, isEmpty);
    expect(find.bySemanticsLabel(RegExp('One|Guests')), findsNothing);
    semantics.dispose();
  });

  testWidgets('the header stays and works in every state', (tester) async {
    for (final data in [
      const CatchData<List<String>>.loading(),
      const CatchData.ready(['Asha']),
      empty,
      failed,
    ]) {
      await pump(tester, data, header: true);
      await tester.tap(find.text('This month'));
    }
    expect(taps, List.filled(4, 'header'));
  });

  testWidgets('an empty or failed page shows that alone, centered', (
    tester,
  ) async {
    for (final (data, words) in [
      (empty, 'No guests yet'),
      (failed, 'It didn’t load'),
    ]) {
      await pump(tester, data);
      expect(find.byType(CatchSection), findsNothing);
      final center = tester.getCenter(find.text(words));
      expect(center.dx, closeTo(195, 1));
      expect(center.dy, inInclusiveRange(844 * .3, 844 * .7));
    }
  });

  testWidgets('the aside loads in its own column', (tester) async {
    await pump(tester, const CatchData.loading(), width: 1280);
    expect(of(tester, 'Later').top, of(tester, 'Guests').top);
    expect(of(tester, 'Later').left, greaterThan(of(tester, 'Guests').right));
  });

  testWidgets('the order without an aside loads as it will stand', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final data in [
      const CatchData<String>.loading(),
      const CatchData.ready('Asha'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            child: CatchScreen(
              body: CatchDataBody<String>(
                data: data,
                sample: 'Name',
                sectionsBuilder: (name) => [Text('$name first')],
                asideBuilder: (name) => [Text('$name beside')],
                stackedBuilder: (name) => [
                  Text('$name beside'),
                  Text('$name first'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.getTopLeft(find.textContaining('beside')).dy,
        lessThan(tester.getTopLeft(find.textContaining('first')).dy),
      );
    }
  });

  testWidgets('a form or a page to read keeps its lane in every state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final data in [
      const CatchData<String>.loading(),
      const CatchData.ready('Asha'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            child: CatchScreen(
              body: CatchDataBody<String>(
                data: data,
                sample: 'Name',
                lane: CatchPageBodySize.reading,
                sectionsBuilder: (name) => [
                  section('Guests', [name]),
                ],
              ),
            ),
          ),
        ),
      );
      expect(of(tester, 'Guests').width, 600);
    }
  });
}
