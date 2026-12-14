import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _ground = Color(0xFFFFFFFF);
const _shellGround = Color(0xFFEEEEEE);
const _bottomInset = 34.0;

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 800);
  tester.view.padding = const FakeViewPadding(bottom: _bottomInset);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(theme: CatchThemeMode.day, child: child),
    ),
  );
  // The scroll metrics arrive after the first frame.
  await tester.pump();
}

Widget _page({required double contentHeight, Color ground = _ground}) =>
    CatchScaffold.workspace(
      backgroundColor: ground,
      footer: const CatchDock(
        primary: CatchDockAction(label: 'Continue with phone'),
      ),
      body: ListView(
        children: [
          SizedBox(key: const ValueKey('content'), height: contentHeight),
        ],
      ),
    );

BoxDecoration _surface(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find.byKey(const ValueKey<String>('catch_dock.bar')),
            )
            .decoration
        as BoxDecoration;

void main() {
  testWidgets('the dock paints the page ground through the home indicator', (
    tester,
  ) async {
    await _pump(tester, _page(contentHeight: 100));

    expect(_surface(tester).color, _ground);
    final bar = tester.getRect(
      find.byKey(const ValueKey<String>('catch_dock.bar')),
    );
    expect(bar.bottom, 800);
    final button = tester.getRect(find.byType(CatchButton));
    expect(800 - button.bottom, greaterThanOrEqualTo(_bottomInset));
  });

  testWidgets('the hairline shows only while content runs on beneath', (
    tester,
  ) async {
    await _pump(tester, _page(contentHeight: 100));
    expect(_surface(tester).border, isNull);

    await _pump(tester, _page(contentHeight: 3000));
    expect(_surface(tester).border, isNotNull);

    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pump();
    expect(_surface(tester).border, isNull);
  });

  testWidgets('scrolling updates the dock without rebuilding the body', (
    tester,
  ) async {
    // The dock follows the body's scroll as an app bar does: a scroll
    // rebuilds the dock alone, never the page around it.
    var bodyBuilds = 0;
    await _pump(
      tester,
      CatchScaffold.workspace(
        footer: const CatchDock(
          primary: CatchDockAction(label: 'Continue with phone'),
        ),
        body: Builder(
          builder: (context) {
            bodyBuilds += 1;
            return ListView(children: const [SizedBox(height: 3000)]);
          },
        ),
      ),
    );
    final builds = bodyBuilds;
    expect(_surface(tester).border, isNotNull);

    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pump();

    expect(_surface(tester).border, isNull);
    expect(bodyBuilds, builds);
  });

  testWidgets('a shell dock takes the ground of the page above it', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScaffold.workspace(
        backgroundColor: _shellGround,
        footer: const CatchDock(
          primary: CatchDockAction(label: 'Continue with phone'),
        ),
        body: _page(contentHeight: 3000),
      ),
    );

    final surfaces = tester
        .widgetList<DecoratedBox>(
          find.byKey(const ValueKey<String>('catch_dock.bar')),
        )
        .map((box) => box.decoration as BoxDecoration)
        .toList();
    expect(surfaces.map((surface) => surface.color), everyElement(_ground));
    expect(surfaces.map((surface) => surface.border), everyElement(isNotNull));
  });

  testWidgets('the dock text scrolls past a fifth of the screen', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScaffold.workspace(
        body: const SizedBox.shrink(),
        footer: CatchDock(
          primary: const CatchDockAction(label: 'Confirm'),
          footer: Column(
            children: [
              for (var line = 0; line < 40; line++) Text('Footnote $line'),
            ],
          ),
        ),
      ),
    );

    final footer = tester.getRect(
      find.ancestor(
        of: find.text('Footnote 0'),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(footer.height, lessThanOrEqualTo(800 / 5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom content sits on the same surface', (tester) async {
    await _pump(
      tester,
      CatchScaffold.workspace(
        backgroundColor: _ground,
        body: ListView(children: const [SizedBox(height: 100)]),
        footer: const CatchDock.custom(child: Text('Demo controls')),
      ),
    );

    expect(_surface(tester).color, _ground);
    expect(find.text('Demo controls'), findsOneWidget);
  });
}
