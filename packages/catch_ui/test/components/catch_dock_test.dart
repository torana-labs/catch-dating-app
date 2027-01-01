import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_action_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  CatchDock dock, {
  double width = 400,
  double bottomPadding = 0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  tester.view.padding = FakeViewPadding(bottom: bottomPadding);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: Material(
          type: MaterialType.transparency,
          child: Align(alignment: Alignment.bottomCenter, child: dock),
        ),
      ),
    ),
  );
}

CatchButton _button(WidgetTester tester, String label) =>
    tester.widget<CatchButton>(
      find.ancestor(of: find.text(label), matching: find.byType(CatchButton)),
    );

void main() {
  testWidgets('auto is a bar on phones and tablets, a card on desktops', (
    tester,
  ) async {
    const dock = CatchDock(primary: CatchDockAction(label: 'Publish'));
    await _pump(tester, dock);
    expect(find.byKey(const ValueKey('catch_dock.bar')), findsOneWidget);
    await _pump(tester, dock, width: 700);
    expect(find.byKey(const ValueKey('catch_dock.bar')), findsOneWidget);
    await _pump(tester, dock, width: 1000);
    expect(find.byKey(const ValueKey('catch_dock.card')), findsOneWidget);
    expect(find.byType(CatchSurface), findsOneWidget);
  });

  testWidgets('a bar puts the text secondary before the primary', (
    tester,
  ) async {
    var published = 0;
    await _pump(
      tester,
      CatchDock(
        primary: CatchDockAction(
          label: 'Publish',
          onPressed: () => published++,
        ),
        secondary: const CatchDockAction(label: 'Preview'),
      ),
      bottomPadding: 34,
    );
    expect(_button(tester, 'Publish').fullWidth, isTrue);
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.widgetWithText(CatchButton, 'Publish'),
              matching: find.byKey(const ValueKey('catch_button.face')),
            ),
          )
          .height,
      CatchButtonTokens.largeHeight,
    );
    expect(_button(tester, 'Preview').variant, CatchButtonVariant.quiet);
    expect(
      tester.getRect(find.text('Preview')).right,
      lessThan(tester.getRect(find.text('Publish')).left),
    );
    final bar = tester.getRect(find.byKey(const ValueKey('catch_dock.bar')));
    expect(bar.bottom, 800);
    expect(
      tester.getRect(find.widgetWithText(CatchButton, 'Publish')).bottom,
      lessThanOrEqualTo(800 - 34),
    );
    await tester.tap(find.text('Publish'));
    expect(published, 1);
  });

  testWidgets('a footer with one quiet action draws it outlined and full', (
    tester,
  ) async {
    var done = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: Material(
            child: Center(
              child: SizedBox(
                width: 350,
                child: CatchActionRow(
                  secondary: CatchDockAction(
                    label: 'Done',
                    onPressed: () => done++,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final button = _button(tester, 'Done');
    expect(button.variant, CatchButtonVariant.secondary);
    final face = find.byKey(const ValueKey('catch_button.face'));
    expect(tester.getSize(face), const Size(350, 48));
    final decoration =
        tester.widget<DecoratedBox>(face).decoration as BoxDecoration;
    expect(decoration.color, Colors.transparent);
    expect((decoration.border! as Border).top.color.a, 1);
    await tester.tap(find.text('Done'));
    expect(done, 1);
  });

  testWidgets('stacked, only the words of the quiet action take the tap', (
    tester,
  ) async {
    var discarded = 0;
    await _pump(
      tester,
      CatchDock(
        primary: CatchDockAction(
          label: 'Save and tell everyone who is coming',
          onPressed: () {},
        ),
        secondary: CatchDockAction(
          label: 'Discard',
          destructive: true,
          onPressed: () => discarded++,
        ),
      ),
    );
    final words = tester.getRect(find.text('Discard'));
    final main = tester.getRect(
      find.text('Save and tell everyone who is coming'),
    );
    expect(words.bottom, lessThan(main.top));
    await tester.tapAt(Offset(350, words.center.dy));
    expect(discarded, 0);
    await tester.tap(find.text('Discard'));
    expect(discarded, 1);
  });

  testWidgets('while one of the two is being done the other takes no taps', (
    tester,
  ) async {
    for (final width in [390.0, 1000.0]) {
      for (final secondRuns in [true, false]) {
        final pressed = <String>[];
        CatchDock dock({required bool busy}) => CatchDock(
          header: TextButton(
            onPressed: () => pressed.add('header'),
            child: const Text('What changes?'),
          ),
          primary: CatchDockAction(
            key: const ValueKey('publish'),
            label: 'Publish',
            loading: busy && !secondRuns,
            onPressed: () => pressed.add('publish'),
          ),
          secondary: CatchDockAction(
            key: const ValueKey('save'),
            label: 'Save draft',
            loading: busy && secondRuns,
            onPressed: () => pressed.add('save'),
          ),
        );
        await _pump(tester, dock(busy: false), width: width);
        final save = find.byKey(const ValueKey('save'));
        final publish = find.byKey(const ValueKey('publish'));
        final before = [
          for (final button in find.byType(CatchButton).evaluate()) button.size,
        ];
        await _pump(tester, dock(busy: true), width: width);
        expect(
          [
            for (final button in find.byType(CatchButton).evaluate())
              button.size,
          ],
          before,
          reason: '$width: nothing moves',
        );
        expect(
          tester.widget<CatchButton>(save).status,
          secondRuns ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        );
        await tester.tapAt(tester.getCenter(save));
        await tester.tapAt(tester.getCenter(publish));
        var reached = false;
        // Nor does a keyboard start the one that waits.
        for (var at = 0; at < 3; at++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final ring = find.byKey(const ValueKey('catch_button.focus_ring'));
          if (ring.evaluate().isNotEmpty) {
            reached = true;
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          }
        }
        expect(reached, isTrue, reason: 'Tab reaches a button');
        expect(pressed, isEmpty, reason: '$width, second runs: $secondRuns');
        await tester.tap(find.text('What changes?'));
        expect(pressed, ['header']);
      }
    }
  });

  testWidgets('a summary replaces the secondary action', (tester) async {
    await _pump(
      tester,
      const CatchDock(
        primary: CatchDockAction(label: 'Book'),
        secondary: CatchDockAction(label: 'Later'),
        summary: Text('₹1,200'),
        placement: CatchDockPlacement.bar,
      ),
    );
    expect(find.text('₹1,200'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
  });

  testWidgets('a loading primary shows the busy state', (tester) async {
    await _pump(
      tester,
      const CatchDock(primary: CatchDockAction(label: 'Save', loading: true)),
    );
    expect(
      tester.widget<CatchButton>(find.byType(CatchButton)).status,
      CatchButtonStatus.loading,
    );
  });
}
