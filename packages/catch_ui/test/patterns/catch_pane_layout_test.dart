import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget host(Widget child, {required double width}) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, height: 400, child: child),
    ),
  ),
);

void main() {
  testWidgets('a narrow list shows one pane, the detail once it is open', (
    tester,
  ) async {
    Widget layout({required bool open}) => host(
      CatchPaneLayout(
        pattern: CatchPaneLayoutMode.listDetail,
        detailOpen: open,
        children: const [Text('List'), Text('Detail')],
      ),
      width: 560,
    );
    await tester.pumpWidget(layout(open: false));
    expect(find.text('List'), findsOneWidget);
    expect(find.text('Detail'), findsNothing);
    await tester.pumpWidget(layout(open: true));
    expect(find.text('List'), findsNothing);
    expect(find.text('Detail'), findsOneWidget);
  });

  test('the list splits where the web does', () {
    expect(CatchPaneLayout.splitWidthOf(CatchPaneLayoutMode.listDetail), 600);
  });

  testWidgets('the top bar starts where the words of the list do', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget screen(Widget body) => MaterialApp(
      theme: CatchTheme.light,
      home: CatchRoot(
        child: CatchScreen.fixed(
          topBar: const CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Sends',
          ),
          body: body,
        ),
      ),
    );
    Widget words(String text) =>
        CatchPane(child: CatchPageBody.sections([Text(text)]));
    double left(String text) => tester.getTopLeft(find.text(text)).dx;

    await tester.pumpWidget(
      screen(
        CatchPaneLayout(
          pattern: CatchPaneLayoutMode.listDetail,
          children: [words('List'), words('Detail')],
        ),
      ),
    );
    await tester.pump();
    expect(left('Sends'), left('List'));

    await tester.pumpWidget(screen(words('Alone')));
    await tester.pump();
    expect(left('Sends'), left('Alone'));

    // A view that is kept alive behind another one has no say in the bar.
    Widget views({required bool panes}) => screen(
      Stack(
        children: [
          Offstage(
            offstage: !panes,
            child: TickerMode(
              enabled: panes,
              child: CatchPaneLayout(
                pattern: CatchPaneLayoutMode.listDetail,
                children: [words('List'), words('Detail')],
              ),
            ),
          ),
          if (!panes) words('Alone'),
        ],
      ),
    );
    await tester.pumpWidget(views(panes: true));
    await tester.pump();
    expect(left('Sends'), left('List'));
    await tester.pumpWidget(views(panes: false));
    await tester.pump();
    expect(left('Sends'), left('Alone'));
  });

  testWidgets('an editor puts the form between the step list and preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget editor(double width) => host(
      const CatchPaneLayout(
        pattern: CatchPaneLayoutMode.editor,
        children: [
          SizedBox(key: ValueKey('form'), height: 100),
          SizedBox(key: ValueKey('preview'), height: 100),
          SizedBox(key: ValueKey('steps'), height: 100),
        ],
      ),
      width: width,
    );
    await tester.pumpWidget(editor(1400));
    final steps = tester.getRect(find.byKey(const ValueKey('steps')));
    final form = tester.getRect(find.byKey(const ValueKey('form')));
    final preview = tester.getRect(find.byKey(const ValueKey('preview')));
    expect(steps.width, CatchPaneLayout.editorStepsWidth);
    expect(form.width, 600);
    expect(preview.width, 320);
    expect(steps.right, lessThan(form.left));
    expect(form.right, lessThan(preview.left));
    // What a window leaves between the page's sides.
    for (final window in [1023.0, 1024.0, 1100.0]) {
      await tester.pumpWidget(editor(window - 2 * 48));
      expect(find.byKey(const ValueKey('preview')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('form'))).width,
        window - 2 * 48 - 600,
      );
    }
    await tester.pumpWidget(editor(900));
    expect(find.byKey(const ValueKey('preview')), findsNothing);
    expect(find.byKey(const ValueKey('steps')), findsNothing);
    expect(find.byKey(const ValueKey('form')), findsOneWidget);
  });

  testWidgets('operations caps the console and adds the live pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        const CatchPaneLayout(
          pattern: CatchPaneLayoutMode.operations,
          children: [
            SizedBox.expand(key: ValueKey('console')),
            SizedBox.expand(key: ValueKey('live')),
          ],
        ),
        width: 1400,
      ),
    );
    final console = tester.getRect(find.byKey(const ValueKey('console')));
    final live = tester.getRect(find.byKey(const ValueKey('live')));
    expect(live.width, 360);
    expect(live.right - console.left, 1040);
  });

  testWidgets("a pane's page takes its sides and gaps from the pane", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget page(String name) => CatchPane(
      key: ValueKey(name),
      child: CatchPageBody.sections([
        for (final part in ['one', 'two'])
          SizedBox(key: ValueKey('$name $part'), height: 40),
      ]),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: CatchPaneLayout(
            pattern: CatchPaneLayoutMode.listDetail,
            children: [page('list'), page('detail')],
          ),
        ),
      ),
    );
    for (final (name, side, gap) in [('list', 20, 28), ('detail', 48, 40)]) {
      final pane = tester.getRect(find.byKey(ValueKey(name)));
      final one = tester.getRect(find.byKey(ValueKey('$name one')));
      final two = tester.getRect(find.byKey(ValueKey('$name two')));
      expect(one.left - pane.left, side, reason: name);
      expect(pane.right - one.right, side, reason: name);
      expect(two.top - one.bottom, gap, reason: name);
    }
  });

  testWidgets('a feed splits 40 apart from 960 and stacks 24 apart below', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget feed(double width) => host(
      const SingleChildScrollView(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.feed,
          children: [
            SizedBox(key: ValueKey('main'), height: 300),
            SizedBox(key: ValueKey('side'), height: 120),
          ],
        ),
      ),
      width: width,
    );
    await tester.pumpWidget(feed(1100));
    var main = tester.getRect(find.byKey(const ValueKey('main')));
    var side = tester.getRect(find.byKey(const ValueKey('side')));
    expect(side.width, 360);
    expect(side.left - main.right, 40);
    expect(side.top, main.top);
    expect(side.height, 120);
    await tester.pumpWidget(feed(700));
    main = tester.getRect(find.byKey(const ValueKey('main')));
    side = tester.getRect(find.byKey(const ValueKey('side')));
    expect(main.width, 700);
    expect(side.top - main.bottom, 24);
  });
}
