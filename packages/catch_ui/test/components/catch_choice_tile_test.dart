import 'dart:ui' show CheckedState, Tristate;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: SizedBox(width: 320, child: child)),
);

void main() {
  testWidgets(
    'one checked target includes copy, keyboard action and disabled state',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        var selected = false;
        var enabled = true;
        var calls = 0;
        late StateSetter rebuild;
        const key = ValueKey('described-choice');
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return CatchChoiceTile(
                  key: key,
                  title: 'Invite only',
                  variant: CatchChoiceTileVariant.tile,
                  subtitle: 'Use the invitation code.',
                  selected: selected,
                  onTap: enabled ? () => calls++ : null,
                );
              },
            ),
          ),
        );
        var data = tester.getSemantics(find.byKey(key)).getSemanticsData();
        expect(data.label, 'Invite only\nUse the invitation code.');
        expect(data.flagsCollection.isChecked != CheckedState.none, isTrue);
        expect(data.flagsCollection.isChecked == CheckedState.isTrue, isFalse);
        expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(data.flagsCollection.isEnabled == Tristate.isTrue, isTrue);
        expect(find.bySemanticsLabel(data.label), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(calls, 1);
        final card = tester.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byType(CatchChoiceTile),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final edge = (card.decoration as BoxDecoration).border! as Border;
        expect(edge.top.width, CatchStroke.focus);
        rebuild(() {
          selected = true;
          enabled = false;
        });
        await pumpUi(tester);
        data = tester.getSemantics(find.byKey(key)).getSemanticsData();
        expect(data.flagsCollection.isChecked == CheckedState.isTrue, isTrue);
        expect(data.flagsCollection.isEnabled == Tristate.isTrue, isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        await tester.tap(find.text('Use the invitation code.'));
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        expect(calls, 1);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
}
