import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _gap = CatchComponentLayout.floatingActionGap;
const _dock = CatchDock(
  key: ValueKey('dock'),
  primary: CatchDockAction(label: 'Publish'),
);

CatchFloatingAction _action({VoidCallback? onPressed}) => CatchFloatingAction(
  label: 'Map',
  icon: CatchIcons.map,
  onPressed: onPressed,
);

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  double width = 400,
  double bottomPadding = 0,
  double keyboard = 0,
  double textScale = 1,
  CatchThemeMode theme = CatchThemeMode.day,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  tester.view.padding = FakeViewPadding(bottom: bottomPadding);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(theme: theme, child: screen),
    ),
  );
}

Rect _rect(WidgetTester tester) =>
    tester.getRect(find.byType(CatchFloatingAction));

double _clearance(WidgetTester tester) => tester
    .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
    .padding!
    .resolve(TextDirection.ltr)
    .bottom;

void main() {
  testWidgets(
    'it is a 44 px ink pill with a glyph and a word, and calls back',
    (tester) async {
      var pressed = 0;
      await _pump(
        tester,
        CatchScreen(
          body: const SizedBox(height: 2000),
          floatingAction: _action(onPressed: () => pressed++),
        ),
      );
      final t = CatchTokens.of(tester.element(find.text('Map')));
      expect(tester.widget<Text>(find.text('Map')).style!.color, t.surface);
      final box = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(CatchFloatingAction),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, t.ink);
      expect(decoration.boxShadow, isNotEmpty);
      expect(
        _rect(tester).height,
        greaterThanOrEqualTo(CatchPlatformTokens.minimumInteractiveExtent),
      );
      await tester.tap(find.text('Map'));
      expect(pressed, 1);
    },
  );

  testWidgets('without a callback it takes no room', (tester) async {
    await _pump(
      tester,
      CatchScreen(
        body: const SizedBox(height: 2000),
        floatingAction: _action(),
      ),
      bottomPadding: 34,
    );
    expect(find.text('Map'), findsNothing);
    expect(_clearance(tester), 34);
  });

  testWidgets('it sits centered above the home indicator, over a body that '
      'keeps its size and scrolls clear of it', (tester) async {
    await _pump(
      tester,
      CatchScreen(
        body: const SizedBox(height: 2000),
        floatingAction: _action(onPressed: () {}),
      ),
      bottomPadding: 34,
    );
    final action = _rect(tester);
    expect(action.center.dx, 200);
    expect(action.bottom, 800 - 34 - _gap);
    expect(tester.getRect(find.byType(SingleChildScrollView)).bottom, 800);
    expect(_clearance(tester), 34 + _gap + action.height);
  });

  testWidgets('it sits above a floating bottom bar', (tester) async {
    await _pump(
      tester,
      CatchTabViewportScope(
        index: 0,
        bottomBarPlacement: CatchTabViewportScopePlacement.floating,
        bottomOverlayInset: 90,
        child: CatchScreen(
          body: const SizedBox(height: 2000),
          floatingAction: _action(onPressed: () {}),
        ),
      ),
      bottomPadding: 34,
    );
    expect(_rect(tester).bottom, 800 - 90 - _gap);
    expect(_clearance(tester), 90 + _gap + _rect(tester).height);
  });

  testWidgets('it sits above a dock over the body and one below it', (
    tester,
  ) async {
    for (final width in [400.0, 1000.0]) {
      await _pump(
        tester,
        CatchScreen(
          body: const SizedBox(height: 2000),
          dock: _dock,
          floatingAction: _action(onPressed: () {}),
        ),
        width: width,
      );
      final viewport = tester.getRect(find.byType(SingleChildScrollView));
      expect(
        _rect(tester).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const ValueKey('dock'))).top,
        ),
      );
      expect(viewport.bottom - _clearance(tester), _rect(tester).top);
    }
  });

  testWidgets('it is away while the keyboard is open', (tester) async {
    await _pump(
      tester,
      CatchScreen(
        body: const SizedBox(height: 2000),
        floatingAction: _action(onPressed: () {}),
      ),
      keyboard: 300,
    );
    expect(find.byType(CatchFloatingAction), findsNothing);
    expect(_clearance(tester), 0);
  });

  testWidgets('the body keeps its state as the action comes and goes', (
    tester,
  ) async {
    Future<void> show(VoidCallback? onPressed) => _pump(
      tester,
      CatchScreen(
        body: const SizedBox(height: 2000),
        floatingAction: _action(onPressed: onPressed),
      ),
    );
    await show(null);
    final before = tester.state<ScrollableState>(find.byType(Scrollable));
    before.position.jumpTo(120);
    await show(() {});
    final after = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(after, same(before));
    expect(after.position.pixels, 120);
  });

  testWidgets('a screen reader hears it by its word, after the page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      CatchScreen(
        body: const Column(
          children: [
            Text('First row'),
            SizedBox(height: 700),
            Text('Last row'),
          ],
        ),
        dock: CatchDock(
          primary: CatchDockAction(label: 'Publish', onPressed: () {}),
        ),
        floatingAction: _action(onPressed: () {}),
      ),
    );
    expect(
      tester.getSemantics(find.byType(CatchFloatingAction)),
      isSemantics(
        label: 'Map',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    final order = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label.split('\n').first,
    ];
    expect(
      order.where(const {'First row', 'Last row', 'Map', 'Publish'}.contains),
      ['First row', 'Last row', 'Map', 'Publish'],
    );
    semantics.dispose();
  });

  testWidgets('a long word wraps inside a 320 px page at double text size', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen(
        body: const SizedBox(height: 2000),
        floatingAction: CatchFloatingAction(
          label: 'Show every event on the map',
          icon: CatchIcons.map,
          onPressed: () {},
        ),
      ),
      width: 320,
      textScale: 2,
      theme: CatchThemeMode.night,
    );
    expect(tester.takeException(), isNull);
    expect(_rect(tester).left, greaterThanOrEqualTo(CatchSpacing.screenPx));
    expect(_clearance(tester), _rect(tester).height + _gap);
  });
}
