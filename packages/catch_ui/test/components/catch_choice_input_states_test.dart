import 'dart:ui' show Tristate;

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: child),
);
void main() {
  testWidgets('each choice goes in and out by itself', (tester) async {
    var selected = <int>{1};
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => CatchChoiceInput<int>(
            values: const [1, 2],
            itemLabelBuilder: (value) => 'Value $value',
            selected: selected,
            onChanged: (next) => setState(() => selected = next),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Value 2'));
    await tester.pump();
    expect(selected, {1, 2});
    await tester.tap(find.text('Value 1'));
    await tester.pump();
    expect(selected, {2});
  });

  testWidgets(
    'same-label choices keep separate value identities through reorder',
    (tester) async {
      var values = [1, 2];
      var selected = <int>{1};
      late StateSetter rebuild;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return CatchChoiceInput<int>(
                values: values,
                itemLabelBuilder: (_) => 'Mumbai',
                selected: selected,
                onChanged: (next) => setState(() => selected = next),
              );
            },
          ),
        ),
      );
      Finder choice(int value) => find.descendant(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is KeyedSubtree &&
              widget.key is ValueKey<int> &&
              (widget.key! as ValueKey<int>).value == value,
        ),
        matching: find.byType(CatchChip),
      );
      final firstState = tester.state(choice(1));
      final secondState = tester.state(choice(2));
      expect(find.text('Mumbai'), findsNWidgets(2));
      await tester.tap(choice(2));
      await tester.pump();
      expect(selected, {1, 2});
      rebuild(() => values = [2, 1]);
      await tester.pump();
      expect(tester.state(choice(1)), same(firstState));
      expect(tester.state(choice(2)), same(secondState));
      expect(selected, {1, 2});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('one semantic target retains keyboard and disabled behavior', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      var enabled = true;
      var presses = 0;
      late StateSetter rebuild;
      const key = ValueKey('choice');
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return CatchChip.selectable(
                key: key,
                label: 'Morning',
                selected: true,
                onChanged: enabled ? (_) => presses++ : null,
              );
            },
          ),
        ),
      );
      var data = tester.getSemantics(find.byKey(key)).getSemanticsData();
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(find.bySemanticsLabel('Morning'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(presses, 1);
      // A selected chip shows by its fill, with no tick.
      expect(find.byIcon(CatchIcons.check), findsNothing);
      rebuild(() => enabled = false);
      await pumpUi(tester);
      data = tester.getSemantics(find.byKey(key)).getSemanticsData();
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(data.flagsCollection.isEnabled == Tristate.isTrue, isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(find.byKey(key));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(presses, 1);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}
