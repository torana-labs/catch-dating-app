import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_top_bar_fade_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Records the scroll state the screen publishes.
class _ScrollProbe extends StatelessWidget {
  const _ScrollProbe(this.seen);

  final List<bool> seen;

  @override
  Widget build(BuildContext context) {
    seen.add(CatchScreenScope.scrolledOf(context));
    return const SizedBox(key: ValueKey('probe'), height: 2000);
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  double width = 400,
  double topPadding = 0,
  double bottomPadding = 0,
  double keyboard = 0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  tester.view.padding = FakeViewPadding(top: topPadding, bottom: bottomPadding);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(theme: CatchThemeMode.day, child: screen),
    ),
  );
}

const _bodyKey = ValueKey('body');

EdgeInsetsGeometry? _bodyPadding(WidgetTester tester) => tester
    .widget<SliverPadding>(find.byKey(const ValueKey('catch_screen.body')))
    .padding;

const _dock = CatchDock(
  key: ValueKey('dock'),
  primary: CatchDockAction(label: 'Publish'),
);

void main() {
  test('the scroll state is false outside a screen', () {
    expect(const CatchScreenScopeData(scrolled: false).scrolled, isFalse);
  });

  testWidgets('the screen publishes scrolled once the body passes 4 px', (
    tester,
  ) async {
    final seen = <bool>[];
    await _pump(
      tester,
      CatchScreen(
        topBar: const CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Guests',
        ),
        body: _ScrollProbe(seen),
      ),
    );
    expect(seen.last, isFalse);
    await tester.dragFrom(const Offset(200, 500), const Offset(0, -3));
    await tester.pump();
    expect(seen.last, isFalse);
    await tester.dragFrom(const Offset(200, 500), const Offset(0, -40));
    await tester.pump();
    expect(seen.last, isTrue);
    // Back to the top in one step, so no fling or bounce is left running.
    tester.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(0);
    await tester.pump();
    expect(seen.last, isFalse);
  });

  testWidgets('a body that scrolls itself is heard too', (tester) async {
    final seen = <bool>[];
    await _pump(
      tester,
      CatchScreen.fixed(
        body: Builder(
          builder: (context) {
            seen.add(CatchScreenScope.scrolledOf(context));
            return ListView(
              children: [for (var i = 0; i < 200; i++) Text('Row $i')],
            );
          },
        ),
      ),
    );
    expect(seen.last, isFalse);
    await tester.dragFrom(const Offset(200, 500), const Offset(0, -80));
    await tester.pump();
    expect(seen.last, isTrue);
  });

  testWidgets('the top bar sits above the body; a subject bar over the hero', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchScreen(
        topBar: CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Tool'),
        body: SizedBox(key: ValueKey('body'), height: 100),
      ),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('body'))).top,
      tester.getRect(find.byType(CatchTopBar)).bottom,
    );
    await _pump(
      tester,
      const CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.subject,
          title: 'Subject',
        ),
        body: SizedBox(key: ValueKey('body'), height: 100),
      ),
    );
    expect(tester.getRect(find.byKey(const ValueKey('body'))).top, 0);
    expect(tester.getRect(find.byType(CatchTopBar)).top, 0);
  });

  testWidgets('the body runs under the dock, which takes the device inset', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchScreen(
        body: SizedBox(key: ValueKey('body'), height: 2000),
        dock: _dock,
      ),
      bottomPadding: 34,
    );
    final dock = tester.getRect(find.byKey(const ValueKey('dock')));
    expect(dock.bottom, 800);
    final viewport = tester.getRect(find.byType(CustomScrollView));
    expect(viewport.bottom, 800);
    expect(
      _bodyPadding(tester),
      EdgeInsets.only(bottom: dock.height + CatchDockTokens.fadeExtent),
    );
    expect(find.byKey(const ValueKey('catch_dock.bar')), findsOneWidget);
  });

  testWidgets('a card dock on a wide window stays below the body', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchScreen(
        body: SizedBox(key: ValueKey('body'), height: 2000),
        dock: _dock,
      ),
      width: 1000,
    );
    expect(
      tester.getRect(find.byType(CustomScrollView)).bottom,
      tester.getRect(find.byKey(const ValueKey('dock'))).top,
    );
    expect(_bodyPadding(tester), EdgeInsets.zero);
    expect(find.byKey(const ValueKey('catch_screen.fade')), findsNothing);
  });

  testWidgets('inside a shell the dock clears a floating bottom bar', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchTabViewportScope(
        index: 0,
        bottomBarPlacement: CatchTabViewportScopePlacement.floating,
        bottomOverlayInset: 90,
        child: CatchScreen(body: SizedBox(height: 2000), dock: _dock),
      ),
      bottomPadding: 34,
    );
    expect(tester.getRect(find.byKey(const ValueKey('dock'))).bottom, 710);
  });

  testWidgets('the overlay covers the top bar and the body', (tester) async {
    await _pump(
      tester,
      const CatchScreen(
        topBar: CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Tool'),
        body: SizedBox(height: 100),
        overlay: SizedBox.expand(key: ValueKey('overlay')),
      ),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('overlay'))),
      const Rect.fromLTWH(0, 0, 400, 800),
    );
  });

  testWidgets('an offset the body starts at counts as scrolled', (
    tester,
  ) async {
    final seen = <bool>[];
    final controller = ScrollController(initialScrollOffset: 48);
    addTearDown(controller.dispose);
    await _pump(
      tester,
      PrimaryScrollController(
        controller: controller,
        child: CatchScreen(body: _ScrollProbe(seen)),
      ),
    );
    await tester.pump();
    expect(seen.last, isTrue);
  });

  group('what the whole app reports', () {
    const offline = CatchBannerStatus(
      id: 'offline',
      label: 'Offline',
      message: 'You are offline',
    );

    Widget withStatus(Widget screen) =>
        CatchBannerStatusScope(statuses: const [offline], child: screen);

    testWidgets('ends the top bar and is cleared for the body', (tester) async {
      late List<CatchBannerStatus> inner;
      await _pump(
        tester,
        withStatus(
          CatchScreen(
            topBar: const CatchTopBar(
              variant: CatchTopBarVariant.tool,
              title: 'Guests',
            ),
            body: Builder(
              builder: (context) {
                inner = CatchBannerStatusScope.of(context);
                return const SizedBox(key: ValueKey('body'), height: 100);
              },
            ),
          ),
        ),
      );
      expect(find.text('You are offline'), findsOneWidget);
      final bar = tester.getRect(find.byType(CatchTopBar));
      final message = tester.getRect(find.text('You are offline'));
      final body = tester.getRect(find.byKey(const ValueKey('body')));
      expect(
        message.top,
        greaterThan(tester.getRect(find.text('Guests')).bottom),
      );
      expect(message.bottom, lessThanOrEqualTo(bar.bottom));
      expect(body.top, greaterThanOrEqualTo(bar.bottom));
      expect(inner, isEmpty);
    });

    testWidgets('a page that did not load says why, unless it knows better', (
      tester,
    ) async {
      Widget failed({IconData? icon}) => CatchBannerStatusScope(
        statuses: const [
          CatchBannerStatus(
            id: 'offline',
            label: 'Offline',
            failure: 'Check your internet.',
          ),
        ],
        child: CatchScreen(
          body: CatchErrorState(
            icon: icon,
            title: 'People didn’t load',
            message: 'Try again in a moment.',
            onRetry: () {},
            retryLabel: 'Try again',
          ),
        ),
      );
      await _pump(tester, failed());
      expect(find.text('People didn’t load'), findsOneWidget);
      expect(find.text('Check your internet.'), findsOneWidget);
      expect(find.text('Try again in a moment.'), findsNothing);

      // A refusal has its own icon and its own words.
      await _pump(tester, failed(icon: CatchIcons.block));
      expect(find.text('Try again in a moment.'), findsOneWidget);
      expect(find.text('Check your internet.'), findsNothing);
    });

    testWidgets('ends a bar over a hero, on ground of its own', (tester) async {
      double? top;
      final screen = CatchScreen(
        topBar: const CatchTopBar(
          variant: CatchTopBarVariant.subject,
          title: 'Night',
        ),
        body: Builder(
          key: const ValueKey('hero'),
          builder: (context) {
            top = MediaQuery.paddingOf(context).top;
            return const SizedBox(height: 300);
          },
        ),
      );
      await _pump(tester, screen, topPadding: 47);
      final bar = tester.getSize(find.byType(CatchTopBar)).height;
      expect(top, 47);

      await _pump(tester, withStatus(screen), topPadding: 47);
      expect(
        find.descendant(
          of: find.byType(CatchTopBar),
          matching: find.text('You are offline'),
        ),
        findsOneWidget,
      );
      // The fade shows from the start, so the words never stand on a photo.
      expect(
        tester
            .widget<CatchTopBarFadeSurface>(find.byType(CatchTopBarFadeSurface))
            .always,
        isTrue,
      );
      // The hero still starts at the top, and its words below the line.
      expect(tester.getRect(find.byKey(const ValueKey('hero'))).top, 0);
      final line = tester.getSize(find.byType(CatchTopBar)).height - bar;
      expect(line, greaterThan(0));
      expect(top, 47 + line);
    });

    testWidgets('a full-bleed screen shows none and runs edge to edge', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      await _pump(
        tester,
        withStatus(
          const CatchScreen.fullBleed(
            body: SizedBox.expand(key: ValueKey('map')),
          ),
        ),
        bottomPadding: 34,
      );
      expect(find.text('You are offline'), findsNothing);
      expect(
        tester.getRect(find.byKey(const ValueKey('map'))),
        const Rect.fromLTWH(0, 0, 400, 800),
      );
    });
  });

  group('frame', () {
    testWidgets('without a top bar the body starts below the status bar', (
      tester,
    ) async {
      await _pump(
        tester,
        const CatchScreen(body: SizedBox(key: _bodyKey, height: 100)),
        topPadding: 47,
      );
      expect(tester.getTopLeft(find.byKey(_bodyKey)).dy, 47);
    });

    testWidgets('a scrolling body ends clear of the device inset', (
      tester,
    ) async {
      await _pump(
        tester,
        const CatchScreen(body: SizedBox(key: _bodyKey, height: 2000)),
        bottomPadding: 34,
      );
      expect(_bodyPadding(tester), const EdgeInsets.only(bottom: 34));
    });

    testWidgets('inside a shell the body clears the floating bar once', (
      tester,
    ) async {
      await _pump(
        tester,
        const CatchTabViewportScope(
          index: 0,
          bottomBarPlacement: CatchTabViewportScopePlacement.floating,
          bottomOverlayInset: 90,
          child: CatchScreen(body: SizedBox(key: _bodyKey, height: 2000)),
        ),
        bottomPadding: 34,
      );
      expect(_bodyPadding(tester), const EdgeInsets.only(bottom: 90));
    });

    testWidgets('the dock rides above the keyboard', (tester) async {
      await _pump(
        tester,
        const CatchScreen(body: SizedBox(height: 2000), dock: _dock),
        keyboard: 300,
      );
      expect(tester.getRect(find.byKey(const ValueKey('dock'))).bottom, 500);
    });

    testWidgets('the scrolling body is the primary scroll view', (
      tester,
    ) async {
      await _pump(
        tester,
        const CatchScreen(body: SizedBox(key: _bodyKey, height: 2000)),
      );
      final scrollView = tester.element(find.byType(CustomScrollView));
      final primary = PrimaryScrollController.of(scrollView);
      expect(primary.hasClients, isTrue);
      expect(
        primary.position,
        same(Scrollable.of(tester.element(find.byKey(_bodyKey))).position),
      );
    });
  });
}
