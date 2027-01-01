import 'dart:ui' show CheckedState, Tristate;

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
  for (final mode in CatchChipMode.values) {
    for (final allowEmpty in [false, true]) {
      testWidgets('$mode clear=$allowEmpty selection policy', (tester) async {
        var selected = <int>{1};
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, setState) => CatchChoiceInput<int>(
                values: const [1, 2],
                itemLabelBuilder: (value) => 'Value $value',
                selected: selected,
                mode: mode,
                allowEmptySelection: allowEmpty,
                onChanged: (next) => setState(() => selected = next),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Value 1'));
        await tester.pump();
        expect(selected, allowEmpty ? isEmpty : {1});
        await tester.tap(find.text('Value 2'));
        await tester.pump();
        expect(
          selected,
          mode == CatchChipMode.multiple && !allowEmpty ? {1, 2} : {2},
        );
      });
    }
  }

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
                mode: CatchChipMode.single,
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
      expect(selected, {2});
      rebuild(() => values = [2, 1]);
      await tester.pump();
      expect(tester.state(choice(1)), same(firstState));
      expect(tester.state(choice(2)), same(secondState));
      expect(selected, {2});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one checked semantic target retains keyboard and disabled behavior',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        var mode = CatchChipMode.single;
        var enabled = true;
        var presses = 0;
        late StateSetter rebuild;
        const key = ValueKey('choice');
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return CatchChip.choice(
                  key: key,
                  label: 'Morning',
                  selected: true,
                  mode: mode,
                  onPressed: enabled ? () => presses++ : null,
                );
              },
            ),
          ),
        );
        final state = tester.state(find.byKey(key));
        var data = tester.getSemantics(find.byKey(key)).getSemanticsData();
        expect(data.flagsCollection.isChecked != CheckedState.none, isTrue);
        expect(data.flagsCollection.isChecked == CheckedState.isTrue, isTrue);
        expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(data.flagsCollection.isSelected != Tristate.none, isFalse);
        expect(find.bySemanticsLabel('Morning'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(presses, 1);
        rebuild(() => mode = CatchChipMode.multiple);
        await tester.pump();
        expect(tester.state(find.byKey(key)), same(state));
        data = tester.getSemantics(find.byKey(key)).getSemanticsData();
        expect(data.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
        // A selected chip shows by its fill, with no tick.
        expect(find.byIcon(CatchIcons.check), findsNothing);
        rebuild(() => enabled = false);
        await pumpUi(tester);
        data = tester.getSemantics(find.byKey(key)).getSemanticsData();
        expect(data.flagsCollection.isChecked == CheckedState.isTrue, isTrue);
        expect(data.flagsCollection.isEnabled == Tristate.isTrue, isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        await tester.tap(find.byKey(key));
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(presses, 1);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
}
