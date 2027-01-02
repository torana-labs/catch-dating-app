import 'dart:ui' show CheckedState, Tristate;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Widget _app(Widget child, {double scale = 1}) => MaterialApp(
  theme: CatchTheme.light,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Scaffold(body: SizedBox(width: 320, child: child)),
  ),
);

void main() {
  for (final (scale, grows) in [(1.0, false), (2.0, true)]) {
    testWidgets('a day keeps its text off the edge at $scale text', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: CatchRoot(
              child: Column(
                children: [
                  SizedBox(
                    width: 48 * scale,
                    child: CatchChoiceTile(
                      title: 'Wed',
                      subtitle: '27',
                      trailing: const CatchMarker(size: CatchMarkerSize.sm),
                      variant: CatchChoiceTileVariant.day,
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final tile = tester.getRect(find.byType(CatchChoiceTile));
      expect(tile.height, grows ? greaterThan(64) : 64);
      expect(
        tester.getRect(find.text('Wed')).top - tile.top,
        greaterThanOrEqualTo(CatchSpacing.micro6),
      );
      expect(
        tile.bottom - tester.getRect(find.byType(CatchMarker)).bottom,
        greaterThanOrEqualTo(CatchSpacing.micro6),
      );
    });
  }

  testWidgets('days stand level when a wide number shrinks to fit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        scale: 1.5,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final day in ['8', '28'])
              SizedBox(
                width: 46,
                child: CatchChoiceTile(
                  title: 'Wed',
                  subtitle: day,
                  variant: CatchChoiceTileVariant.day,
                  onTap: () {},
                ),
              ),
          ],
        ),
      ),
    );
    final [one, two] = [
      for (final tile in find.byType(CatchChoiceTile).evaluate())
        tester.getSize(find.byWidget(tile.widget)),
    ];
    expect(two.height, one.height);
  });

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

  testWidgets('nothing cuts the check mark of a picked tile', (tester) async {
    await tester.pumpWidget(
      _app(
        CatchChoiceTile(
          variant: CatchChoiceTileVariant.tile,
          contractExemption: 'Nothing is stored here.',
          title: 'Long table dinner',
          selected: true,
          onTap: () {},
        ),
      ),
    );
    final tile = tester.getRect(find.byType(CatchChoiceTile));
    final mark = tester.getRect(find.byIcon(CatchIcons.check));
    expect(tile.contains(mark.topLeft), isTrue);
    expect(tile.contains(mark.bottomRight), isTrue);
    expect(find.byType(CatchChoiceTile), paintsExactlyCountTimes(#clipRect, 0));
  });
}
