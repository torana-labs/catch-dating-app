import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _pages = [
  CatchOption(value: 'overview', label: 'Overview'),
  CatchOption(value: 'guests', label: 'Guests', count: 34),
  CatchOption(value: 'functions', label: 'Functions'),
  CatchOption(value: 'travel', label: 'Travel'),
  CatchOption(value: 'rooms', label: 'Rooms'),
];

Future<List<String>> _pump(
  WidgetTester tester, {
  String selected = 'overview',
  List<CatchOption<String>> options = _pages,
  ValueListenable<double>? position,
  double textScale = 1,
  double width = 350,
}) async {
  final chosen = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: CatchRoot(
          size: CatchWindowSize.compact,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: CatchPageTabBar<String>.pages(
                selected: selected,
                options: options,
                label: 'Pages',
                position: position,
                onChanged: chosen.add,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await pumpUi(tester);
  return chosen;
}

Rect _line(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('catch_page_rail.line')));

void main() {
  testWidgets('a line as wide as its word stands under the open page', (
    tester,
  ) async {
    final chosen = await _pump(tester, selected: 'guests');
    final word = tester
        .getRect(find.text('Guests'))
        .expandToInclude(tester.getRect(find.text('34')));
    expect(_line(tester).left, moreOrLessEquals(word.left, epsilon: 1));
    expect(_line(tester).right, moreOrLessEquals(word.right, epsilon: 1));
    expect(_line(tester).top, greaterThanOrEqualTo(word.bottom));

    await tester.tap(find.text('Overview'));
    expect(chosen, ['overview']);
  });

  testWidgets('the first word starts at the edge of the page', (tester) async {
    await _pump(tester);
    expect(tester.getTopLeft(find.text('Overview')).dx, 0);
  });

  testWidgets('the line follows the swipe between two pages', (tester) async {
    final position = ValueNotifier<double>(0);
    addTearDown(position.dispose);
    await _pump(tester, position: position);
    final from = _line(tester);

    position.value = 1;
    await tester.pump();
    final to = _line(tester);
    expect(to.left, tester.getTopLeft(find.text('Guests')).dx);

    position.value = 0.5;
    await tester.pump();
    expect(_line(tester).left, (from.left + to.left) / 2);
    expect(_line(tester).width, (from.width + to.width) / 2);
  });

  testWidgets('words that do not fit scroll, with the open one in sight', (
    tester,
  ) async {
    await _pump(tester, selected: 'rooms', width: 240);
    final word = tester.getRect(find.text('Rooms'));
    expect(word.left, greaterThanOrEqualTo(0));
    expect(word.right, lessThanOrEqualTo(240));
  });

  testWidgets('large text makes the row taller instead of cutting the words', (
    tester,
  ) async {
    await _pump(tester, textScale: 3);
    final bar = tester.getRect(find.byType(CatchPageTabBar<String>));
    final word = tester.getRect(find.text('Overview'));
    expect(word.top, greaterThanOrEqualTo(bar.top));
    expect(word.bottom, lessThanOrEqualTo(_line(tester).top));
  });

  testWidgets('a screen reader hears each page, its count and which is open', (
    tester,
  ) async {
    await _pump(tester, selected: 'guests');
    expect(
      tester.getSemantics(find.bySemanticsLabel('Guests 34')),
      isSemantics(isSelected: true, isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Overview')),
      isSemantics(isSelected: false, isButton: true, hasTapAction: true),
    );
  });
}
