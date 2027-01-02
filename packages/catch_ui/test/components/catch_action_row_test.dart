import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required double width,
    double scale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 800),
          textScaler: TextScaler.linear(scale),
        ),
        child: CatchRoot(
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    ),
  );
  Rect face(WidgetTester tester, String label) => tester.getRect(
    find.descendant(
      of: find.widgetWithText(CatchButton, label),
      matching: find.byKey(const ValueKey('catch_button.face')),
    ),
  );

  testWidgets('a button fills up to 600, then keeps to its words', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (label, width, expected) in const [
      ('Save', 350.0, 350.0),
      ('Save', 600.0, 600.0),
      ('Save', 900.0, CatchButtonTokens.fillMinWidth),
    ]) {
      var taps = 0;
      await pump(
        tester,
        CatchButton(label: label, fullWidth: true, onPressed: () => taps++),
        width: width,
      );
      expect(face(tester, label).width, expected);
      expect(face(tester, label).left, 0);
      // What is beside a narrower one is not the button.
      await tester.tapAt(Offset(width - 10, face(tester, label).center.dy));
      expect(taps, width > 600 ? 0 : 1);
    }
    const long = 'Send the invitation to everybody who came';
    await pump(
      tester,
      CatchButton(label: long, fullWidth: true, onPressed: () {}),
      width: 900,
    );
    expect(
      face(tester, long).width,
      inExclusiveRange(CatchButtonTokens.fillMinWidth, 600),
    );
    expect(tester.getSize(find.text(long)).height, lessThan(30));
  });

  testWidgets('two that weigh the same share the line while both fit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final row = CatchActionRow.equal([
      CatchDockAction(label: 'Move up', onPressed: () {}),
      CatchDockAction(label: 'Move down', onPressed: () {}),
    ]);
    await pump(tester, row, width: 350);
    expect(face(tester, 'Move up').width, face(tester, 'Move down').width);
    expect(face(tester, 'Move up').top, face(tester, 'Move down').top);
    expect(face(tester, 'Move down').right, 350);
    await pump(tester, row, width: 900);
    expect(face(tester, 'Move down').right, 600);
    await pump(tester, row, width: 220, scale: 2);
    expect(
      face(tester, 'Move down').top,
      greaterThan(face(tester, 'Move up').bottom),
    );
    expect(face(tester, 'Move up').width, 220);
  });

  testWidgets('a quiet action stays beside a long main one that fits', (
    tester,
  ) async {
    await pump(
      tester,
      CatchActionRow(
        primary: CatchDockAction(
          label: 'Invite all 24 people again',
          onPressed: () {},
        ),
        secondary: CatchDockAction(label: 'Choose', onPressed: () {}),
      ),
      width: 350,
    );
    expect(
      (tester.getCenter(find.text('Choose')).dy -
              face(tester, 'Invite all 24 people again').center.dy)
          .abs(),
      lessThan(2),
    );
  });

  testWidgets('of two that weigh the same, one being done holds only itself', (
    tester,
  ) async {
    var taps = 0;
    await pump(
      tester,
      CatchActionRow.equal([
        CatchDockAction(
          key: const ValueKey('ready'),
          label: 'Ready',
          loading: true,
          onPressed: () => taps++,
        ),
        CatchDockAction(label: 'Arrived', onPressed: () => taps++),
      ]),
      width: 350,
    );
    await tester.tapAt(tester.getCenter(find.text('Arrived')));
    expect(taps, 1);
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('ready'))));
    expect(taps, 1);
  });

  testWidgets('a quiet action is words at the start, alone or beside another', (
    tester,
  ) async {
    CatchDockAction action(String label, {bool quiet = false}) =>
        CatchDockAction(
          label: label,
          emphasis: quiet
              ? CatchDockActionEmphasis.quiet
              : CatchDockActionEmphasis.primary,
          onPressed: () {},
        );
    await pump(
      tester,
      CatchActionRow(secondary: action('Disconnect', quiet: true)),
      width: 350,
    );
    expect(tester.getTopLeft(find.text('Disconnect')).dx, 0);
    expect(face(tester, 'Disconnect').width, lessThan(120));
    await pump(
      tester,
      CatchActionRow.equal([action('Pause'), action('Cancel', quiet: true)]),
      width: 350,
    );
    expect(
      tester.getTopLeft(find.text('Cancel')).dx,
      greaterThanOrEqualTo(face(tester, 'Pause').right + 12),
    );
    expect(face(tester, 'Pause').width, greaterThan(160));
    expect(
      tester.getCenter(find.text('Cancel')).dy,
      moreOrLessEquals(tester.getCenter(find.text('Pause')).dy, epsilon: 0.5),
    );
  });

  testWidgets('a quiet job beside a main one goes on while that one works', (
    tester,
  ) async {
    for (final (emphasis, expected) in const [
      (CatchDockActionEmphasis.primary, 0),
      (CatchDockActionEmphasis.quiet, 1),
    ]) {
      var taps = 0;
      await pump(
        tester,
        CatchActionRow(
          primary: CatchDockAction(
            label: 'Connect',
            loading: true,
            onPressed: () {},
          ),
          secondary: CatchDockAction(
            label: 'Check again',
            emphasis: emphasis,
            onPressed: () => taps++,
          ),
        ),
        width: 350,
      );
      await tester.tapAt(tester.getCenter(find.text('Check again')));
      expect(taps, expected, reason: '$emphasis');
    }
  });
}
