import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _lists = [
  CatchOption(value: 'booked', label: 'In', count: 34),
  CatchOption(value: 'asked', label: 'Ask', count: 3),
  CatchOption(value: 'line', label: 'Wait', count: 8),
  CatchOption(value: 'gone', label: 'Out'),
];

Future<List<String>> _pump(
  WidgetTester tester, {
  List<CatchOption<String>> options = _lists,
  double width = 350,
  double textScale = 1,
  bool changes = true,
}) async {
  final chosen = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: CatchRoot(
          size: CatchWindowSize.compact,
          register: CatchRegister.quiet,
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: CatchMetricPicker<String>(
                  selected: 'booked',
                  label: 'Show',
                  options: options,
                  onChanged: changes ? chosen.add : null,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return chosen;
}

Set<double> _tops(WidgetTester tester) => {
  for (final tile in find.byType(CatchSurface).evaluate())
    tester.getTopLeft(find.byWidget(tile.widget)).dy,
};

void main() {
  testWidgets('all four share one line, and a press lists what it counts', (
    tester,
  ) async {
    final chosen = await _pump(tester);
    expect(_tops(tester), hasLength(1));
    await tester.tap(find.text('Wait'));
    expect(chosen, ['line']);
  });

  testWidgets('each label stands over its number', (tester) async {
    await _pump(tester);
    expect(
      tester.getBottomLeft(find.text('In')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('34')).dy),
    );
  });

  testWidgets('a count that is not known yet is a dash', (tester) async {
    await _pump(tester);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('a label too long for a quarter of the line makes two lines', (
    tester,
  ) async {
    await _pump(
      tester,
      options: const [
        CatchOption(value: 'booked', label: 'Checked in', count: 34),
        CatchOption(value: 'asked', label: 'Ask', count: 3),
        CatchOption(value: 'line', label: 'Wait', count: 8),
        CatchOption(value: 'gone', label: 'Out', count: 2),
      ],
    );
    expect(_tops(tester), hasLength(2));
    expect(tester.getSize(find.text('Checked in')).height, lessThan(24));
  });

  testWidgets('large text takes more lines and cuts nothing', (tester) async {
    await _pump(tester, textScale: 3);
    expect(tester.takeException(), isNull);
    expect(_tops(tester).length, greaterThan(1));
  });

  testWidgets('a screen reader hears the group, its count and the choice', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('In 34')),
      isSemantics(isSelected: true, isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ask 3')),
      isSemantics(isSelected: false, isButton: true, hasTapAction: true),
    );
  });

  testWidgets('one Tab reaches a number, and Enter chooses it', (tester) async {
    final chosen = await _pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(chosen, ['asked']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('numbers that only tell choose nothing', (tester) async {
    await _pump(tester, changes: false);
    expect(
      tester.getSemantics(find.bySemanticsLabel('In 34')),
      isSemantics(isSelected: true, hasTapAction: false),
    );
  });
}
