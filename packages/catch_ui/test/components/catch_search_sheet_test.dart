import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _items = [
  CatchSelectionMenuItem(value: 'AT', label: 'Austria', searchTerms: ['+43']),
  CatchSelectionMenuItem(
    value: 'CI',
    label: 'Côte d’Ivoire',
    searchTerms: ['+225'],
  ),
  CatchSelectionMenuItem(value: 'IN', label: 'India', searchTerms: ['+91']),
  CatchSelectionMenuItem(value: 'NZ', label: 'New Zealand', sublabel: 'NZDT'),
];

Future<List<String?>> _open(
  WidgetTester tester, {
  String? value = 'AT',
  List<CatchSelectionMenuItem<String>> items = _items,
  Size size = const Size(390, 812),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final picked = <String?>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked.add(
              await showCatchSearchSheet<String>(
                context: context,
                title: 'Country code',
                searchHint: 'Search countries',
                noMatches: 'No country matches',
                items: items,
                value: value,
                pinned: const ['IN'],
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpUi(tester);
  return picked;
}

List<String> _labels(WidgetTester tester, [Finder? within]) => [
  for (final row in tester.widgetList<CatchMenuRow<String>>(
    within == null
        ? find.byType(CatchMenuRow<String>)
        : find.descendant(
            of: within,
            matching: find.byType(CatchMenuRow<String>),
          ),
  ))
    row.item.label,
];

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await pumpUi(tester);
}

void main() {
  testWidgets('the pinned and the chosen one sit over the rest, once', (
    tester,
  ) async {
    await _open(tester);
    expect(
      _labels(tester, find.byKey(const ValueKey('catch-search-sheet-pinned'))),
      ['India', 'Austria'],
    );
    expect(_labels(tester), [
      'India',
      'Austria',
      'Côte d’Ivoire',
      'New Zealand',
    ]);
    final chosen = tester.widgetList<CatchMenuRow<String>>(
      find.byType(CatchMenuRow<String>),
    );
    expect(
      [
        for (final row in chosen)
          if (row.item.selected) row.item.label,
      ],
      ['Austria'],
    );
  });

  testWidgets('typing keeps what has a word starting with it', (tester) async {
    await _open(tester);
    for (final (typed, found) in [
      ('zea', ['New Zealand']),
      ('cote', ['Côte d’Ivoire']),
      ('ivo', ['Côte d’Ivoire']),
      ('NEW Z', ['New Zealand']),
      ('nzd', ['New Zealand']),
      ('91', ['India']),
      ('+22', ['Côte d’Ivoire']),
      ('land', <String>[]),
    ]) {
      await _type(tester, typed);
      expect(_labels(tester), found, reason: typed);
    }
    expect(find.text('No country matches'), findsOneWidget);
    await _type(tester, '');
    expect(_labels(tester), hasLength(4));
  });

  testWidgets('a tap picks and closes', (tester) async {
    final picked = await _open(tester);
    await tester.tap(find.text('New Zealand'));
    await pumpUi(tester);
    expect(picked, ['NZ']);
    expect(find.byType(CatchSearchSheet<String>), findsNothing);
  });

  testWidgets('a long list builds as it scrolls, and a search starts at its '
      'top', (tester) async {
    await _open(
      tester,
      items: [
        ..._items,
        for (var i = 0; i < 300; i++)
          CatchSelectionMenuItem(value: '$i', label: 'Place $i'),
      ],
    );
    expect(_labels(tester).length, lessThan(120));
    await tester.drag(find.text('Place 3'), const Offset(0, -500));
    await pumpUi(tester);
    await _type(tester, 'place');
    expect(
      tester.getTopLeft(find.text('Place 0')).dy,
      greaterThan(tester.getBottomLeft(find.byType(TextField)).dy),
    );
  });

  testWidgets('large text fits a small phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
  });
}
