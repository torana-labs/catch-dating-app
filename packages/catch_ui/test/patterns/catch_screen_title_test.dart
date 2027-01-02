import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_fade_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_title_transition.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _body = SizedBox(key: ValueKey('body'), height: 2000);

Future<void> _pump(
  WidgetTester tester, {
  CatchTopBarVariant variant = CatchTopBarVariant.tool,
  String title = 'Sales',
  String? status,
  CatchTitleCard? card,
  CatchDock? dock,
  Widget body = _body,
  double width = 400,
  double textScale = 1,
  bool reducedMotion = false,
  bool highContrast = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  tester.view.padding = const FakeViewPadding(top: 40);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reducedMotion,
          highContrast: highContrast,
        ),
        child: child!,
      ),
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: CatchScreen(
          topBar: CatchTopBar(
            variant: variant,
            title: title,
            status: status,
            back: variant == CatchTopBarVariant.tabHome
                ? null
                : const CatchTopBarBack(),
          ),
          titleCard: card,
          dock: dock,
          body: body,
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _inBar(String text) =>
    find.descendant(of: find.byType(CatchTopBar), matching: find.text(text));

Finder _inCard(String text) =>
    find.descendant(of: find.byType(CatchTitleCard), matching: find.text(text));

ScrollPosition _page(WidgetTester tester) => PrimaryScrollController.of(
  tester.element(find.byType(CustomScrollView)),
).position;

Future<void> _scrollTo(WidgetTester tester, double offset) async {
  _page(tester).jumpTo(offset);
  await tester.pump();
}

/// How much larger than its own size [text] paints.
double _scaleOf(WidgetTester tester, Finder text) =>
    tester.getRect(text).width / tester.getSize(text).width;

void main() {
  // A tab's title is 20 in its bar; a pushed page's is 17 in its capsule.
  const large = CatchTopBarTokens.largeTitleSize / 20;
  const largePushed = CatchTopBarTokens.largeTitleSize / 17;

  group('a title on the bar\'s own line', () {
    testWidgets('starts large and shrinks as the page scrolls', (tester) async {
      await _pump(tester, variant: CatchTopBarVariant.tabHome);
      expect(_scaleOf(tester, _inBar('Sales')), closeTo(large, 0.01));
      final start = tester.getRect(_inBar('Sales')).left;

      await _scrollTo(tester, CatchTopBarTokens.titleCollapseExtent / 2);
      expect(_scaleOf(tester, _inBar('Sales')), closeTo((large + 1) / 2, 0.01));

      await _scrollTo(tester, 300);
      expect(_scaleOf(tester, _inBar('Sales')), 1);
      expect(tester.getRect(_inBar('Sales')).left, start);
    });

    testWidgets('never changes the bar\'s height or moves the page under it', (
      tester,
    ) async {
      await _pump(tester, status: 'Page live');
      final bar = tester.getRect(find.byType(CatchTopBar));
      expect(
        tester.getRect(find.byKey(const ValueKey('body'))).top,
        bar.bottom,
      );
      for (final offset in [10.0, 30.0, 300.0]) {
        await _scrollTo(tester, offset);
        expect(tester.getRect(find.byType(CatchTopBar)), bar);
        expect(
          tester.getRect(find.byKey(const ValueKey('body'))).top,
          bar.bottom - offset,
        );
      }
    });

    testWidgets('grows only as far as it fits', (tester) async {
      await _pump(tester, title: 'The Long Monsoon Supper Club');
      final title = tester.getRect(_inBar('The Long Monsoon Supper Club'));
      expect(title.right, lessThanOrEqualTo(400));
      expect(
        _scaleOf(tester, _inBar('The Long Monsoon Supper Club')),
        lessThan(large),
      );
    });

    testWidgets('already large in enlarged text, stays as it is', (
      tester,
    ) async {
      await _pump(tester, textScale: 2);
      expect(_scaleOf(tester, _inBar('Sales')), 1);
    });

    testWidgets('changes at once with reduced motion', (tester) async {
      await _pump(tester, reducedMotion: true);
      await _scrollTo(tester, CatchTopBarTokens.titleCollapseExtent - 1);
      expect(_scaleOf(tester, _inBar('Sales')), closeTo(largePushed, 0.01));
      await _scrollTo(tester, CatchTopBarTokens.titleCollapseExtent);
      expect(_scaleOf(tester, _inBar('Sales')), 1);
    });

    testWidgets('keeps the wide row on a wide window', (tester) async {
      await _pump(tester, width: 1000);
      final bar = tester.getRect(find.byType(CatchTopBar));
      expect(bar.height, 40 + CatchTopBarTokens.wideRowHeight);
      expect(_scaleOf(tester, _inBar('Sales')), 1);
      await _scrollTo(tester, 300);
      // Its ground stays whole: no see-through strip, and no fade.
      expect(find.byType(CatchTopBarSurface), findsNothing);
      expect(find.byType(CatchTopBarFadeSurface), findsNothing);
    });
  });

  testWidgets('a page whose offset moves while it lays out moves its title '
      'too', (tester) async {
    Future<void> show(double height) => _pump(
      tester,
      body: SizedBox(key: const ValueKey('body'), height: height),
      dock: CatchDock(
        primary: CatchDockAction(label: 'Save', onPressed: () {}),
      ),
    );
    await show(2000);
    await _scrollTo(tester, 1200);
    expect(_scaleOf(tester, _inBar('Sales')), 1);
    await show(100);
    await pumpUi(tester);
    expect(tester.takeException(), isNull);
    expect(_scaleOf(tester, _inBar('Sales')), closeTo(largePushed, 0.01));
  });

  testWidgets('the bar\'s button and title stay apart for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    final back = tester.getSemantics(find.bySemanticsLabel('Back'));
    final title = tester.getSemantics(find.bySemanticsLabel('Sales'));
    expect(back.id, isNot(title.id));
    expect(title, isSemantics(label: 'Sales', isHeader: true));
    semantics.dispose();
  });

  testWidgets('a screen reader reads the bar before the page under it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, body: const Text('The page'));
    List<String> labels(DebugSemanticsDumpOrder order) {
      final found = <String>[];
      void visit(SemanticsNode node) {
        final data = node.getSemanticsData();
        final label = '${data.label}${data.tooltip}';
        if (label.isNotEmpty) found.add(label);
        node.debugListChildrenInOrder(order).forEach(visit);
      }

      visit(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      return found;
    }

    expect(labels(DebugSemanticsDumpOrder.traversalOrder), [
      'Back',
      'Sales',
      'The page',
    ]);
    semantics.dispose();
  });

  group('a tab\'s ground', () {
    Finder glass() => find.descendant(
      of: find.byType(CatchTopBar),
      matching: find.byType(BackdropFilter),
    );

    testWidgets('is see-through once the page has scrolled', (tester) async {
      await _pump(tester, variant: CatchTopBarVariant.tabHome);
      expect(glass(), findsNothing);
      await _scrollTo(tester, 100);
      expect(glass(), findsOneWidget);
    });

    testWidgets('is solid with high contrast', (tester) async {
      await _pump(
        tester,
        variant: CatchTopBarVariant.tabHome,
        highContrast: true,
      );
      await _scrollTo(tester, 100);
      expect(glass(), findsNothing);
      final solid = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(CatchTopBar),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(
        solid.any(
          (box) =>
              (box.decoration as BoxDecoration).color ==
              CatchTokens.of(tester.element(find.byType(CatchTopBar))).ground,
        ),
        isTrue,
      );
    });

    testWidgets('takes the taps meant for what it covers', (tester) async {
      var taps = 0;
      await _pump(
        tester,
        body: Align(
          alignment: Alignment.topCenter,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(width: 400, height: 2000),
          ),
        ),
      );
      await _scrollTo(tester, 300);
      final bar = tester.getRect(find.byType(CatchTopBar));
      await tester.tapAt(bar.center);
      expect(taps, 0);
      await tester.tapAt(Offset(bar.center.dx, bar.bottom + 20));
      expect(taps, 1);
    });
  });

  testWidgets('a page that loses its title card gives the title back to its '
      'bar', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, card: const CatchTitleCard(line: 'Loading'));
    expect(find.bySemanticsLabel('Sales'), findsOneWidget);
    expect(_inBar('Sales').hitTestable(), findsNothing);
    await _pump(tester);
    await pumpUi(tester);
    expect(tester.takeException(), isNull);
    expect(_inBar('Sales').hitTestable(), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.bySemanticsLabel('Sales'),
      ),
      findsOneWidget,
    );
    await _pump(tester, card: const CatchTitleCard(line: 'Back'));
    await pumpUi(tester);
    expect(tester.takeException(), isNull);
    expect(_inBar('Sales').hitTestable(), findsNothing);
    semantics.dispose();
  });

  group('a pushed page\'s pieces', () {
    Finder pieces() => find.descendant(
      of: find.byType(CatchTopBar),
      matching: find.byType(BackdropFilter),
    );

    testWidgets('start as back alone, and the title gets a capsule as it '
        'shrinks', (tester) async {
      await _pump(tester);
      expect(pieces(), findsOneWidget);
      await _scrollTo(tester, 100);
      expect(pieces(), findsNWidgets(2));
    });

    testWidgets('are solid with high contrast', (tester) async {
      await _pump(tester, highContrast: true);
      await _scrollTo(tester, 100);
      expect(pieces(), findsNothing);
      expect(find.byType(CatchTopBarCapsuleSurface), findsNWidgets(2));
    });

    Future<void> show(WidgetTester tester, CatchScreen screen) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(theme: CatchThemeMode.day, child: screen),
        ),
      );
      await tester.pump();
    }

    CatchMessageList<int> messages() => CatchMessageList<int>(
      messages: [for (var i = 0; i < 40; i++) i],
      itemBuilder: (_, message, _, _) =>
          SizedBox(height: 60, child: Text('message $message')),
    );

    testWidgets('a thread runs under them and its oldest message ends clear', (
      tester,
    ) async {
      var opened = 0;
      await show(
        tester,
        CatchScreen.thread(
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Aanya',
            status: 'Doubles Ladder',
            identity: CatchTopBarIdentity(
              name: 'Aanya',
              label: 'View profile',
              onPressed: () => opened++,
            ),
            back: const CatchTopBarBack(),
          ),
          body: messages(),
        ),
      );
      final bar = tester.getRect(find.byType(CatchTopBar));
      expect(tester.getRect(find.byType(ListView)).top, 0);
      // The title is small from the start, in a capsule with the avatar.
      expect(_scaleOf(tester, _inBar('Aanya')), 1);
      expect(pieces(), findsNWidgets(2));

      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Aanya')),
        isSemantics(isButton: true, hint: 'View profile'),
      );
      semantics.dispose();
      await tester.tap(find.text('Doubles Ladder'));
      expect(opened, 1);

      final list = tester.state<ScrollableState>(find.byType(Scrollable));
      // A lazy list knows its whole length only at its end.
      for (var i = 0; i < 3; i++) {
        list.position.jumpTo(list.position.maxScrollExtent);
        await tester.pump();
      }
      expect(
        tester.getRect(find.text('message 0')).top,
        greaterThanOrEqualTo(bar.bottom),
      );
    });

    testWidgets('any other body that scrolls itself starts below them', (
      tester,
    ) async {
      await show(
        tester,
        CatchScreen.fixed(
          topBar: const CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Rooms',
            back: CatchTopBarBack(),
          ),
          body: ListView(
            padding: EdgeInsets.zero,
            children: const [SizedBox(key: ValueKey('row'), height: 60)],
          ),
        ),
      );
      expect(_scaleOf(tester, _inBar('Rooms')), 1);
      expect(
        tester.getRect(find.byKey(const ValueKey('row'))).top,
        tester.getRect(find.byType(CatchTopBar)).bottom,
      );
    });
  });

  group('a title card', () {
    CatchTitleCard card({VoidCallback? onShare}) => CatchTitleCard(
      meta: const CatchBadge(label: 'Live'),
      line: 'Two guests are waiting.',
      figure: const CatchTitleCardFigure(value: '41,400', label: 'So far'),
      actions: [CatchButton(label: 'Share', onPressed: onShare ?? () {})],
    );

    testWidgets('says the title until it goes under the bar, which then says '
        'it with its status', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, card: card(), status: '41,400 in December');
      expect(_inCard('Sales'), findsOneWidget);
      expect(find.bySemanticsLabel('Sales'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('41,400 in December')), findsNothing);

      await _scrollTo(tester, 200);
      expect(
        tester.getRect(_inCard('Sales')).bottom,
        lessThan(tester.getRect(find.byType(CatchTopBar)).bottom),
      );
      expect(
        find.bySemanticsLabel(RegExp('41,400 in December')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('leads the page, under the bar and above the body', (
      tester,
    ) async {
      await _pump(tester, card: card(), status: '41,400 in December');
      final bar = tester.getRect(find.byType(CatchTopBar));
      final top = tester.getRect(find.byType(CatchTitleCard));
      expect(top.top, bar.bottom);
      expect(
        tester.getRect(find.byKey(const ValueKey('body'))).top,
        top.bottom,
      );
      await _scrollTo(tester, 200);
      expect(tester.getRect(find.byType(CatchTitleCard)).top, bar.bottom - 200);
    });

    testWidgets('keeps a badge its own width where the bar has the title', (
      tester,
    ) async {
      await _pump(tester, card: card());
      final beside = tester.getSize(find.byType(CatchBadge));
      await _pump(tester, card: card(), width: 1024);
      expect(tester.getSize(find.byType(CatchBadge)), beside);
      expect(
        tester.getTopLeft(find.byType(CatchBadge)).dx,
        tester.getTopLeft(find.text('Two guests are waiting.')).dx,
      );
    });

    testWidgets('leaves the title to the bar on a wide window', (tester) async {
      await _pump(
        tester,
        card: card(),
        status: '41,400 in December',
        width: 1000,
      );
      expect(_inBar('Sales'), findsOneWidget);
      expect(_inCard('Sales'), findsNothing);
      expect(_inCard('Two guests are waiting.'), findsOneWidget);
      // The card beside the bar says it already.
      expect(find.text('41,400 in December'), findsNothing);
    });

    testWidgets('keeps the bar one line tall in enlarged text', (tester) async {
      await _pump(
        tester,
        textScale: 2,
        card: card(),
        status: '41,400 in December',
      );
      final short = tester.getSize(find.byType(CatchTopBar)).height;
      await _pump(
        tester,
        title: 'The Long Monsoon Supper Club application',
        textScale: 2,
        card: card(),
        status: '41,400 in December',
      );
      expect(tester.getSize(find.byType(CatchTopBar)).height, short);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reports its action', (tester) async {
      var shared = 0;
      await _pump(
        tester,
        status: '41,400 in December',
        card: card(onShare: () => shared++),
      );
      await tester.tap(find.text('Share'));
      expect(shared, 1);
    });
  });

  testWidgets('a subject bar turns solid as the page\'s heading reaches it and '
      'takes the title once that has gone', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      variant: CatchTopBarVariant.subject,
      title: 'Harbor Social',
      body: const Column(
        children: [
          SizedBox(height: 300),
          CatchScreenTitleMarker(child: SizedBox(height: 40, width: 200)),
          SizedBox(height: 2000),
        ],
      ),
    );
    bool solid() => CatchScreenScope.maybeOf(
      tester.element(find.byType(CatchTopBar)),
    )!.titled;
    final reaches = 300 - tester.getSize(find.byType(CatchTopBar)).height;

    await _scrollTo(tester, reaches - 1);
    expect(solid(), isFalse);
    await _scrollTo(tester, reaches + 4);
    await pumpUi(tester);
    expect(solid(), isTrue);
    expect(find.bySemanticsLabel('Harbor Social'), findsNothing);
    await _scrollTo(tester, reaches + 40);
    await pumpUi(tester);
    expect(find.bySemanticsLabel('Harbor Social'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a revealed field stops below the bar', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(
      tester,
      body: Column(
        children: [
          const SizedBox(height: 600),
          TextField(focusNode: focus),
          const SizedBox(height: 2000),
        ],
      ),
    );
    await _scrollTo(tester, 640);
    final field = find.byType(TextField);
    final bar = tester.getRect(find.byType(CatchTopBar));
    expect(tester.getRect(field).top, lessThan(bar.bottom));
    await Scrollable.ensureVisible(tester.element(field));
    await tester.pump();
    expect(tester.getRect(field).top, greaterThanOrEqualTo(bar.bottom));
  });
}
