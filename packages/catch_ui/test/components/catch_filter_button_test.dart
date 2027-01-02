import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _copy = CatchSearchFieldCopy(
  searchLabel: 'Search',
  closeSearchLabel: 'Close search',
  filterLabel: 'Filter',
  filterCountLabel: (count) => 'Filter, $count on',
  clearTooltip: (label) => 'Clear $label',
);

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onFilter,
  int count = 0,
  double width = 320,
  double textScale = 1,
  String value = '',
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: CatchSearchField(
              copy: _copy,
              value: value,
              filterCount: count,
              onFilter: onFilter,
            ),
          ),
        ),
      ),
    ),
  ),
);

Finder _chip() => find.descendant(
  of: find.byType(CatchSearchField),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.position == DecorationPosition.background &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).borderRadius ==
            BorderRadius.circular(CatchRadius.xs),
  ),
);

void main() {
  testWidgets('no filter button without a callback', (tester) async {
    await _pump(tester);
    expect(find.text('Filter'), findsNothing);
  });

  testWidgets('the filter button is the dial-code chip, 8 px in from the end '
      'of the field, and opens the filters', (tester) async {
    var opened = 0;
    await _pump(tester, onFilter: () => opened++);
    final field = tester.getRect(find.byType(CatchSearchField));
    final chip = tester.getRect(_chip());
    expect(chip.height, CatchStartupTokens.authCountryCodeChipHeight);
    expect(field.right - chip.right, CatchSpacing.s2);
    expect(
      (tester.widget<DecoratedBox>(_chip()).decoration as BoxDecoration).color,
      CatchTokens.of(tester.element(_chip())).tile,
    );
    expect(find.byType(CatchCountBadge), findsNothing);
    await tester.tap(find.text('Filter'));
    expect(opened, 1);
  });

  testWidgets('it counts the filters that are on', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, onFilter: () {}, count: 2);
    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel('Filter, 2 on'), findsOneWidget);
    await _pump(tester, onFilter: () {});
    expect(find.bySemanticsLabel('Filter'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the box has the field corner, and one height with and without '
      'the filter button', (tester) async {
    await _pump(tester);
    final plain = tester.getSize(find.byType(CatchSearchField)).height;
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(CatchControlSurface),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(
      (box.decoration! as BoxDecoration).borderRadius,
      BorderRadius.circular(CatchRadius.interactiveTile),
    );
    await _pump(tester, onFilter: () {});
    expect(tester.getSize(find.byType(CatchSearchField)).height, plain);
    expect(plain, CatchControlMetrics.compactMinHeight);
  });

  testWidgets('it clears only typed text, and keeps the filter button beside '
      'the clear button', (tester) async {
    await _pump(tester, onFilter: () {});
    expect(find.byType(CatchIconAction), findsNothing);
    await tester.enterText(find.byType(EditableText), 'Zoya');
    await tester.pump();
    expect(find.text('Filter'), findsOneWidget);
    await tester.tap(find.byIcon(CatchIcons.clear));
    await tester.pump();
    expect(find.text('Zoya'), findsNothing);
    expect(find.byType(CatchIconAction), findsNothing);
  });

  testWidgets('it holds in a narrow field at double text size, with a query', (
    tester,
  ) async {
    await _pump(
      tester,
      onFilter: () {},
      count: 2,
      width: 288,
      textScale: 2,
      value: 'Zoya',
    );
    expect(tester.takeException(), isNull);
    final field = tester.getRect(find.byType(CatchSearchField));
    expect(tester.getRect(_chip()).right, lessThan(field.right));
  });
}
