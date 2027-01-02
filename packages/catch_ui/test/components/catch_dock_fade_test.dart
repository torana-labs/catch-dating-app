import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';
import '../support/pump_helpers.dart';

// The bottom bar has no surface and no line: the page runs under it and fades
// into its own ground above the actions.

const _rows = 30;
const _rowHeight = 60.0;
const _height = 844.0;
const _homeIndicator = 34.0;

const _primary = CatchDockAction(key: ValueKey('primary'), label: 'Publish');
const _secondary = CatchDockAction(
  key: ValueKey('secondary'),
  label: 'Save draft',
);

Future<void> _pump(
  WidgetTester tester, {
  required CatchDock dock,
  double width = 390,
  double textScale = 1,
  double keyboard = 0,
  CatchThemeMode theme = CatchThemeMode.day,
  Widget? body,
  ValueChanged<int>? onRow,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, _height);
  tester.view.padding = FakeViewPadding(
    bottom: keyboard > 0 ? 0 : _homeIndicator,
  );
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: theme,
        child: CatchScreen(
          topBar: const CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Plan the event',
          ),
          dock: dock,
          body:
              body ??
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < _rows; index++)
                    GestureDetector(
                      key: ValueKey('row-$index'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onRow?.call(index),
                      child: const SizedBox(height: _rowHeight),
                    ),
                ],
              ),
        ),
      ),
    ),
  );
  await pumpUi(tester);
}

Rect _rect(WidgetTester tester, String key) =>
    tester.getRect(find.byKey(ValueKey(key)));

ScrollPosition _pageScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  setUpAll(loadCatchTestFonts);

  for (final width in const [390.0, 320.0]) {
    testWidgets('one action fills the row at $width', (tester) async {
      await _pump(
        tester,
        width: width,
        dock: const CatchDock(primary: _primary),
      );
      final primary = _rect(tester, 'primary');
      expect(primary.left, GeneratedCatchLayoutTokens.gutterCompact);
      expect(primary.right, width - GeneratedCatchLayoutTokens.gutterCompact);
    });

    testWidgets('two actions sit at the two edges at $width', (tester) async {
      await _pump(
        tester,
        width: width,
        dock: const CatchDock(primary: _primary, secondary: _secondary),
      );
      const gutter = GeneratedCatchLayoutTokens.gutterCompact;
      final row = width - gutter * 2;
      final primary = _rect(tester, 'primary');
      final secondary = _rect(tester, 'secondary');
      expect(tester.getRect(find.text('Save draft')).left, gutter);
      expect(secondary.width, greaterThanOrEqualTo(44));
      expect(secondary.height, greaterThanOrEqualTo(44));
      expect(primary.right, width - gutter);
      expect(primary.width, greaterThan(CatchDockTokens.primaryMinWidth - 1));
      expect(
        secondary.width + CatchDockTokens.actionGap + primary.width,
        lessThanOrEqualTo(row),
      );
      expect(secondary.right, lessThan(primary.left));
      expect(
        (primary.center.dy - secondary.center.dy).abs(),
        lessThanOrEqualTo(1),
      );
    });

    testWidgets('at double text the secondary takes the line above at $width', (
      tester,
    ) async {
      await _pump(
        tester,
        width: width,
        textScale: 2,
        dock: const CatchDock(
          primary: CatchDockAction(
            key: ValueKey('primary'),
            label: 'Save changes',
          ),
          secondary: _secondary,
        ),
      );
      const gutter = GeneratedCatchLayoutTokens.gutterCompact;
      final primary = _rect(tester, 'primary');
      expect(primary.left, gutter);
      expect(primary.right, width - gutter);
      expect(tester.getRect(find.text('Save draft')).left, gutter);
      expect(_rect(tester, 'secondary').bottom, lessThanOrEqualTo(primary.top));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a long primary keeps its whole label on a line of its own', (
    tester,
  ) async {
    await _pump(
      tester,
      width: 320,
      dock: const CatchDock(
        primary: CatchDockAction(
          key: ValueKey('primary'),
          label: 'Send to everyone who came',
        ),
        secondary: _secondary,
      ),
    );
    expect(_rect(tester, 'primary').width, 280);
  });

  testWidgets('the page runs under the bar and ends clear of the fade', (
    tester,
  ) async {
    await _pump(
      tester,
      dock: const CatchDock(primary: _primary, secondary: _secondary),
    );
    final fade = _rect(tester, 'catch_screen.fade');
    final primary = _rect(tester, 'primary');
    // 40 px from clear to solid, solid 8 px above the buttons.
    expect(
      primary.top - fade.top,
      CatchDockTokens.fadeExtent + CatchDockTokens.solidLead,
    );
    expect(_rect(tester, 'catch_screen.ground').bottom, _height);
    expect(tester.getRect(find.byType(CustomScrollView)).bottom, _height);

    final position = _pageScroll(tester);
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(_rect(tester, 'row-29').bottom, lessThanOrEqualTo(fade.top));
  });

  testWidgets('taps pass through the fade and stop at the solid ground', (
    tester,
  ) async {
    final taps = <int>[];
    await _pump(
      tester,
      dock: const CatchDock(primary: _primary, secondary: _secondary),
      onRow: taps.add,
    );
    final ground = _rect(tester, 'catch_screen.ground');
    await tester.tapAt(Offset(195, ground.top - 2));
    expect(taps, hasLength(1));

    // Between the two buttons, over content the ground hides.
    await tester.tapAt(Offset(195, _rect(tester, 'primary').center.dy));
    expect(taps, hasLength(1));
  });

  for (final theme in const [CatchThemeMode.day, CatchThemeMode.night]) {
    testWidgets('the fade is the ground of a ${theme.name} screen', (
      tester,
    ) async {
      await _pump(
        tester,
        theme: theme,
        dock: const CatchDock(primary: _primary),
      );
      final ground = CatchTokens.of(
        tester.element(find.byType(CatchDock)),
      ).ground;
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byKey(const ValueKey('catch_screen.fade')),
          matching: find.byType(DecoratedBox),
        ),
      );
      final gradient =
          (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(gradient.colors, [ground.withValues(alpha: 0), ground]);
      expect(
        tester
            .widget<ColoredBox>(
              find.descendant(
                of: find.byKey(const ValueKey('catch_screen.ground')),
                matching: find.byType(ColoredBox),
              ),
            )
            .color,
        ground,
      );
    });
  }

  testWidgets('a focused field comes into view above the bar, not under it', (
    tester,
  ) async {
    final focus = FocusNode();
    final text = TextEditingController();
    addTearDown(focus.dispose);
    addTearDown(text.dispose);
    await _pump(
      tester,
      keyboard: 336,
      dock: const CatchDock(primary: _primary, secondary: _secondary),
      body: Column(
        children: [
          const SizedBox(height: 900),
          CatchTextInput(controller: text, focusNode: focus),
          const SizedBox(height: 900),
        ],
      ),
    );
    await tester.showKeyboard(find.byType(CatchTextInput));
    await pumpUi(tester);
    await pumpUi(tester);
    expect(
      tester.getRect(find.byType(CatchTextInput)).bottom,
      lessThanOrEqualTo(_rect(tester, 'catch_screen.fade').top),
    );
    focus.unfocus();
  });
}
