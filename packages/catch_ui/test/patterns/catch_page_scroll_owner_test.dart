import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The screen frame is the one owner of a page's vertical scroll, and every
// page scroll ends with CatchTabViewportScope.scrollTerminalClearanceOf. On
// iOS the tab bar floats over the page, so each mode is scrolled to its end
// here and its last row must sit fully above the bar.

const _rows = 30;
const _rowHeight = 60.0;
const _homeIndicator = 34.0;

final _items = [
  CatchTabBarItem<String>(id: 'today', icon: CatchIcons.home, label: 'Today'),
  CatchTabBarItem<String>(
    id: 'events',
    icon: CatchIcons.event,
    label: 'Events',
  ),
];

const _dock = CatchDock(
  key: ValueKey('dock'),
  primary: CatchDockAction(label: 'Publish'),
);

const _topBar = CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Page');

List<Widget> _rowsList({String prefix = 'row'}) => [
  for (var index = 0; index < _rows; index++)
    SizedBox(key: ValueKey('$prefix-$index'), height: _rowHeight),
];

Widget _column() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: _rowsList(),
);

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  bool shell = true,
  TargetPlatform platform = TargetPlatform.iOS,
  double keyboard = 0,
  Size size = const Size(400, 800),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  // As the engine reports it: the keyboard takes over the home indicator's
  // padding, and the view padding keeps it.
  tester.view.padding = FakeViewPadding(
    bottom: keyboard > 0 ? 0 : _homeIndicator,
  );
  tester.view.viewPadding = const FakeViewPadding(bottom: _homeIndicator);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: Builder(
          builder: (context) => Theme(
            data: Theme.of(context).copyWith(platform: platform),
            child: shell
                ? CatchAppShell(
                    navigation: CatchTabBar<String>(
                      items: _items,
                      active: 'today',
                      onChanged: (_) {},
                    ),
                    child: screen,
                  )
                : screen,
          ),
        ),
      ),
    ),
  );
}

/// Scrolls every vertical page scroll on screen to its end.
Future<void> _scrollToEnd(WidgetTester tester) async {
  for (final state in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    final position = state.position;
    if (position.axis != Axis.vertical) continue;
    position.jumpTo(
      state.widget.axisDirection == AxisDirection.up
          ? position.minScrollExtent
          : position.maxScrollExtent,
    );
  }
  await tester.pump();
}

double _lastRowBottom(WidgetTester tester, {String last = 'row-29'}) =>
    tester.getRect(find.byKey(ValueKey(last))).bottom;

double _barTop(WidgetTester tester) =>
    tester.getRect(find.byType(CatchTabBar<String>)).top;

void main() {
  group('on iOS the floating bar never covers the end of a page', () {
    testWidgets('a scrolled body', (tester) async {
      await _pump(tester, CatchScreen(topBar: _topBar, body: _column()));
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a filled body', (tester) async {
      await _pump(
        tester,
        CatchScreen(topBar: _topBar, fill: true, body: _column()),
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a pane on a fixed screen', (tester) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPane(
            child: CatchPageBody.screen(
              gap: CatchPageBodyGap.none,
              children: _rowsList(),
            ),
          ),
        ),
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a fixed view of a view screen', (tester) async {
      await _pump(
        tester,
        CatchViewScreen<String>(
          topBar: _topBar,
          label: 'Event views',
          selected: 'past',
          onSelected: (_) {},
          views: [
            CatchScreenView(
              value: 'upcoming',
              label: 'Upcoming',
              body: _column(),
            ),
            CatchScreenView.fixed(
              value: 'past',
              label: 'Past',
              body: CatchPane(
                child: CatchPageBody.screen(
                  gap: CatchPageBodyGap.none,
                  children: _rowsList(),
                ),
              ),
            ),
          ],
        ),
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a scrolled view of a view screen', (tester) async {
      await _pump(
        tester,
        CatchViewScreen<String>(
          topBar: _topBar,
          label: 'Event views',
          selected: 'upcoming',
          onSelected: (_) {},
          views: [
            CatchScreenView(
              value: 'upcoming',
              label: 'Upcoming',
              body: _column(),
            ),
            CatchScreenView(value: 'past', label: 'Past', body: _column()),
          ],
        ),
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a message list, at the newest message', (tester) async {
      await _pump(
        tester,
        CatchScreen.thread(
          topBar: _topBar,
          body: CatchMessageList<int>(
            messages: [for (var index = 0; index < _rows; index++) index],
            itemBuilder: (context, message, older, newer) =>
                SizedBox(key: ValueKey('row-$message'), height: _rowHeight),
          ),
        ),
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a browse pane layout', (tester) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPaneLayout(
            pattern: CatchPaneLayoutMode.browse,
            children: _rowsList(),
          ),
        ),
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });
  });

  group('under a dock the body clears the dock and its fade once', () {
    testWidgets('a scrolled body ends above the fade', (tester) async {
      await _pump(
        tester,
        CatchScreen(topBar: _topBar, dock: _dock, body: _column()),
      );
      await _scrollToEnd(tester);

      final dock = tester.getRect(find.byKey(const ValueKey('dock')));
      expect(dock.bottom, lessThanOrEqualTo(_barTop(tester)));
      expect(_lastRowBottom(tester), dock.top - CatchDockTokens.fadeExtent);
    });

    testWidgets('a pane ends its breathing room above the fade', (
      tester,
    ) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          dock: _dock,
          body: CatchPane(
            child: CatchPageBody.screen(
              gap: CatchPageBodyGap.none,
              children: _rowsList(),
            ),
          ),
        ),
      );
      await _scrollToEnd(tester);

      final dock = tester.getRect(find.byKey(const ValueKey('dock')));
      expect(
        _lastRowBottom(tester),
        dock.top - CatchDockTokens.fadeExtent - CatchSpacing.screenPb,
      );
    });
  });

  group('outside a shell the end clears the home indicator', () {
    testWidgets('a scrolled body', (tester) async {
      await _pump(
        tester,
        CatchScreen(topBar: _topBar, body: _column()),
        shell: false,
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), 800 - _homeIndicator);
    });

    testWidgets('a pane on a fixed screen', (tester) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPane(
            child: CatchPageBody.screen(
              gap: CatchPageBodyGap.none,
              children: _rowsList(),
            ),
          ),
        ),
        shell: false,
      );
      await _scrollToEnd(tester);

      expect(
        _lastRowBottom(tester),
        800 - _homeIndicator - CatchSpacing.screenPb,
      );
    });

    testWidgets('no gap opens above the keyboard', (tester) async {
      await _pump(
        tester,
        CatchScreen(topBar: _topBar, body: _column()),
        shell: false,
        keyboard: 300,
      );
      await _scrollToEnd(tester);

      expect(_lastRowBottom(tester), 800 - 300);
    });
  });

  group('an opening field reveals itself above what covers the frame', () {
    double? obstruction;
    double? overlay;
    Widget probe() => Builder(
      builder: (context) {
        obstruction = CatchFieldVisibilityScope.bottomObstructionOf(context);
        overlay = CatchTabViewportScope.bottomOverlayInsetOf(context);
        return _column();
      },
    );

    testWidgets('the floating bar', (tester) async {
      await _pump(tester, CatchScreen(topBar: _topBar, body: probe()));

      expect(obstruction, greaterThan(0));
      expect(obstruction, overlay);
    });

    testWidgets('a dock, its fade and the bar under it', (tester) async {
      await _pump(
        tester,
        CatchScreen(topBar: _topBar, dock: _dock, body: probe()),
      );

      final dock = tester.getRect(find.byKey(const ValueKey('dock')));
      expect(obstruction, overlay);
      expect(obstruction, 800 - dock.top + CatchDockTokens.fadeExtent);
    });
  });

  testWidgets('on Android the anchored bar adds nothing to the end', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen.fixed(
        topBar: _topBar,
        body: CatchPane(
          child: CatchPageBody.screen(
            gap: CatchPageBodyGap.none,
            children: _rowsList(),
          ),
        ),
      ),
      platform: TargetPlatform.android,
    );
    await _scrollToEnd(tester);

    expect(_lastRowBottom(tester), _barTop(tester) - CatchSpacing.screenPb);
  });

  group('a page has one vertical scroll', () {
    List<SingleChildScrollView> scrollViews(WidgetTester tester) => tester
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .toList();

    // Whether each vertical scroll on screen runs on the screen's primary
    // scroll controller, as a tap on the iOS status bar finds it.
    List<bool> primaries(WidgetTester tester) {
      final primary = PrimaryScrollController.of(
        tester.element(find.byType(CatchTopBar)),
      );
      return [
        for (final state in tester.stateList<ScrollableState>(
          find.byType(Scrollable),
        ))
          if (state.position.axis == Axis.vertical)
            primary.positions.contains(state.position),
      ];
    }

    testWidgets('a page body in a scrolled screen adds none of its own', (
      tester,
    ) async {
      await _pump(
        tester,
        CatchScreen(
          topBar: _topBar,
          body: CatchPageBody.screen(
            gap: CatchPageBodyGap.none,
            children: _rowsList(),
          ),
        ),
      );

      expect(scrollViews(tester), isEmpty);
      expect(find.byType(CustomScrollView), findsOneWidget);
      await _scrollToEnd(tester);
      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('a page body in a bounded box adds no scroll', (tester) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPageBody.screen(
            gap: CatchPageBodyGap.none,
            children: _rowsList().take(3).toList(),
          ),
        ),
      );

      expect(find.byType(Scrollable), findsNothing);
    });

    testWidgets('a pane alone on a fixed screen is the page scroll', (
      tester,
    ) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPane(
            child: CatchPageBody.screen(
              gap: CatchPageBodyGap.none,
              children: _rowsList(),
            ),
          ),
        ),
      );

      expect(scrollViews(tester), hasLength(1));
      expect(primaries(tester), [true]);
      await _scrollToEnd(tester);
      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('an unsplit list and detail shows one primary pane', (
      tester,
    ) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPaneLayout(
            pattern: CatchPaneLayoutMode.listDetail,
            children: [
              CatchPane(child: Column(children: _rowsList())),
              CatchPane(
                child: Column(children: _rowsList(prefix: 'detail')),
              ),
            ],
          ),
        ),
      );

      expect(scrollViews(tester), hasLength(1));
      expect(primaries(tester), [true]);
      await _scrollToEnd(tester);
      expect(_lastRowBottom(tester), lessThanOrEqualTo(_barTop(tester)));
    });

    testWidgets('split panes each scroll, end clear and are not primary', (
      tester,
    ) async {
      await _pump(
        tester,
        CatchScreen.fixed(
          topBar: _topBar,
          body: CatchPaneLayout(
            pattern: CatchPaneLayoutMode.listDetail,
            children: [
              CatchPane(child: Column(children: _rowsList())),
              CatchPane(
                child: Column(children: _rowsList(prefix: 'detail')),
              ),
            ],
          ),
        ),
        shell: false,
        size: const Size(1000, 800),
      );

      expect(scrollViews(tester), hasLength(2));
      expect(primaries(tester), [false, false]);
      await _scrollToEnd(tester);
      const safeBottom = 800 - _homeIndicator;
      expect(_lastRowBottom(tester), lessThanOrEqualTo(safeBottom));
      expect(
        _lastRowBottom(tester, last: 'detail-29'),
        lessThanOrEqualTo(safeBottom),
      );
    });
  });
}
