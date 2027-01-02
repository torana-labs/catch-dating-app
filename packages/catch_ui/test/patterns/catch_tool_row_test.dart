import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Future<void> _pump(WidgetTester tester, Widget child, {double width = 350}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchRoot(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );

Finder _face(String tool) => find.descendant(
  of: find.byKey(ValueKey(tool)),
  matching: find.byKey(const ValueKey('catch_button.face')),
);

void main() {
  testWidgets('tools are 36 tall on the tile fill, 8 apart, 44 to the touch', (
    tester,
  ) async {
    var sorted = 0;
    await _pump(
      tester,
      CatchToolRow(
        children: [
          CatchToolButton(
            key: const ValueKey('sort'),
            label: 'Newest first',
            icon: CatchIcons.sort,
            onPressed: () => sorted++,
          ),
          CatchToolButton(
            key: const ValueKey('filters'),
            label: 'Filters',
            semanticsLabel: 'Filters, 2 on',
            icon: CatchIcons.filters,
            count: 2,
            onPressed: () {},
          ),
        ],
      ),
      width: 600,
    );
    final sort = tester.getRect(_face('sort'));
    final filters = tester.getRect(_face('filters'));
    expect([sort.height, filters.height], [36, 36]);
    expect(filters.left - sort.right, CatchSpacing.s2);
    expect(
      tester.getSize(find.byKey(const ValueKey('sort'))).height,
      greaterThanOrEqualTo(CatchPlatformTokens.minimumInteractiveExtent),
    );
    final face = tester.widget<DecoratedBox>(_face('sort'));
    expect(
      (face.decoration as BoxDecoration).color,
      CatchTokens.light.tile,
      reason: 'the fill of a row\'s button',
    );
    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel('Filters, 2 on'), findsOneWidget);
    await tester.tap(find.text('Newest first'));
    expect(sorted, 1);
  });

  testWidgets('tools that don\'t fit go on to the next line', (tester) async {
    await _pump(
      tester,
      CatchToolRow(
        children: [
          for (final label in ['Stop picking', 'Pick all', 'Filters'])
            CatchToolButton(
              key: ValueKey(label),
              label: label,
              icon: CatchIcons.filters,
              onPressed: () {},
            ),
        ],
      ),
      width: 260,
    );
    final first = tester.getRect(_face('Stop picking'));
    final last = tester.getRect(_face('Filters'));
    expect(last.top, greaterThan(first.bottom));
    expect(last.left, first.left);
  });

  testWidgets('the view menu names the view and opens the others', (
    tester,
  ) async {
    String? picked;
    await _pump(
      tester,
      CatchToolRow(
        children: [
          CatchToolMenu<String>(
            options: const [
              CatchOption(value: 'people', label: 'People'),
              CatchOption(value: 'households', label: 'Households', count: 3),
            ],
            selected: 'people',
            onChanged: (value) => picked = value,
          ),
        ],
      ),
    );
    expect(find.text('Households 3'), findsNothing);
    await tester.tap(find.text('People'));
    await pumpUi(tester);
    expect(
      [
        for (final item in tester.widgetList<CatchMenuRow<String>>(
          find.byType(CatchMenuRow<String>),
        ))
          item.item.selected,
      ],
      [true, false],
      reason: 'the menu marks the view in the list',
    );
    await tester.tap(find.text('Households 3'));
    await pumpUi(tester);
    expect(picked, 'households');
    expect(find.text('Households 3'), findsNothing);
  });

  testWidgets('over a map the menu is a pill that names the choice', (
    tester,
  ) async {
    int? picked;
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: CatchToolMenu<int>.floating(
          icon: CatchIcons.nearMe,
          options: const [
            CatchOption(value: 0, label: 'Any distance'),
            CatchOption(value: 5, label: 'Within 5 km'),
          ],
          selected: 5,
          semanticsLabel: 'Distance, within 5 km',
          onChanged: (value) => picked = value,
        ),
      ),
    );
    expect(find.byIcon(CatchIcons.nearMe), findsOneWidget);
    expect(find.byIcon(CatchIcons.expand), findsOneWidget);
    expect(find.bySemanticsLabel('Distance, within 5 km'), findsOneWidget);
    expect(
      tester.getSize(find.byType(CatchButton)).height,
      greaterThanOrEqualTo(CatchPlatformTokens.minimumInteractiveExtent),
    );
    await tester.tap(find.text('Within 5 km'));
    await pumpUi(tester);
    await tester.tap(find.text('Any distance'));
    await pumpUi(tester);
    expect(picked, 0);
  });
}
