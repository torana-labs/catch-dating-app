import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = Size(393, 852);

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(theme: CatchThemeMode.night, child: screen),
    ),
  );
  await tester.pump();
}

final _empty = CatchEmptyState.because(
  const CatchEmptyReason.fillsItself(
    title: 'No saved events yet',
    message: 'Save events you want to revisit before booking.',
  ),
  key: const ValueKey<String>('empty'),
  icon: CatchIcons.bookmark,
);

CatchTopBar get _topBar =>
    const CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Saved');

void main() {
  testWidgets('a scrolling page centres its sole empty state', (tester) async {
    await _pump(
      tester,
      CatchScreen(
        topBar: _topBar,
        body: CatchPageBody(child: _empty),
      ),
    );
    final empty = tester.getCenter(find.text('No saved events yet'));
    final body = tester.getRect(find.byType(SingleChildScrollView));
    // Centred down the visible body, not pinned under the top bar.
    expect(empty.dy, greaterThan(body.top + body.height * 0.35));
    expect(empty.dy, lessThan(body.top + body.height * 0.65));
    expect(empty.dx, moreOrLessEquals(_size.width / 2, epsilon: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the system screen body centres its sole empty state', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen.fixed(
        topBar: _topBar,
        body: CatchPageBody.screen(child: _empty),
      ),
    );
    final empty = tester.getCenter(find.text('No saved events yet'));
    expect(empty.dy, greaterThan(_size.height * 0.35));
    expect(empty.dy, lessThan(_size.height * 0.65));
    // It fills without making the page scroll.
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(CatchPageBody),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('a body under a header centres in what is left, unscrolled', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen.fixed(
        topBar: _topBar,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(key: ValueKey<String>('header'), height: 200),
            Expanded(child: CatchPageBody.screen(child: _empty)),
          ],
        ),
      ),
    );
    final header = tester.getRect(find.byKey(const ValueKey('header')));
    final pane = tester.getRect(find.byType(CatchPageBody));
    final empty = tester.getCenter(find.text('No saved events yet'));
    expect(pane.top, moreOrLessEquals(header.bottom));
    expect(empty.dy, greaterThan(pane.top + pane.height * 0.35));
    expect(empty.dy, lessThan(pane.top + pane.height * 0.65));
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(CatchPageBody),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('an empty state among other content keeps its own height', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen(
        topBar: _topBar,
        body: CatchPageBody.screen(children: [const Text('Search'), _empty]),
      ),
    );
    final search = tester.getRect(find.text('Search'));
    final empty = tester.getRect(find.byKey(const ValueKey('empty')));
    expect(empty.top - search.bottom, lessThan(80));
    expect(empty.height, lessThan(_size.height / 3));
  });
}
