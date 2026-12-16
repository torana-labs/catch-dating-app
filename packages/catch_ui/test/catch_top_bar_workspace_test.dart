import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// A desktop workspace as the Host shell builds it: the sidebar's wordmark
/// bar, a root list pane and a route pane side by side.
Future<void> _pumpWorkspace(
  WidgetTester tester, {
  required double width,
  String? kicker,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: CatchWorkspaceHeaderLayout(
        child: Row(
          children: [
            if (width > 600)
              SizedBox(
                width: 280,
                child: CatchWorkspacePaneScaffold(
                  title: const CatchTopBar(
                    variant: CatchTopBarVariant.tabHome,
                    title: 'Lantern',
                    subBrand: 'Host',
                  ),
                  body: const SizedBox.shrink(),
                ),
              ),
            Expanded(
              child: CatchNavigationViewport(
                compactPaneId: 'program',
                panes: [
                  CatchWorkspacePane(
                    id: 'events',
                    child: CatchWorkspacePaneScaffold(
                      title: CatchTopBar(
                        variant: CatchTopBarVariant.tabHome,
                        title: 'Events',
                        kicker: kicker,
                      ),
                      body: const SizedBox.shrink(),
                    ),
                  ),
                  const CatchWorkspacePane(
                    id: 'program',
                    child: CatchRoot(
                      child: CatchScreen(
                        topBar: CatchTopBar(
                          variant: CatchTopBarVariant.tool,
                          title: 'Program',
                          back: CatchTopBarBack(),
                        ),
                        body: SizedBox.shrink(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The title's alphabetic baseline, from the top of the window.
double _baseline(WidgetTester tester, String text) =>
    _baselineOf(tester.renderObject<RenderBox>(find.text(text)));

double _baselineOf(RenderBox box) =>
    box.localToGlobal(Offset.zero).dy +
    box.getDryBaseline(
      BoxConstraints.tight(box.size),
      TextBaseline.alphabetic,
    )!;

void main() {
  testWidgets('pane titles side by side share one baseline', (tester) async {
    await _pumpWorkspace(tester, width: 1400);
    final route = _baseline(tester, 'Program');
    expect(_baseline(tester, 'Events'), closeTo(route, 0.01));
    expect(
      _baselineOf(tester.renderObject<RenderBox>(find.byType(CatchWordmark))),
      closeTo(route, 0.01),
    );
  });

  testWidgets('a root title with a kicker keeps the shared baseline', (
    tester,
  ) async {
    await _pumpWorkspace(tester, width: 1400, kicker: 'Wednesday, 7 October');
    expect(
      _baseline(tester, 'Events'),
      closeTo(_baseline(tester, 'Program'), 0.01),
    );
  });

  testWidgets('a phone keeps the compact bar in a single pane', (tester) async {
    await _pumpWorkspace(tester, width: 390);
    final bar = find.byType(CatchTopBar);
    expect(bar, findsOneWidget);
    // A phone's pane keeps the compact bar: its back is the bordered one.
    expect(
      find.descendant(
        of: bar,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CatchIconAction &&
              widget.variant == CatchIconActionVariant.bordered,
        ),
      ),
      findsOneWidget,
    );
  });
}
