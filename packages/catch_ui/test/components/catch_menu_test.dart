import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

void main() {
  Future<void> pumpMenu(
    WidgetTester tester, {
    required List<CatchMenuItem<String>> items,
    void Function(BuildContext context, String value)? onSelected,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => CatchMenu<String>.anchored(
            items: items,
            onSelected: onSelected == null
                ? null
                : (value, _) => onSelected(context, value),
            builder: (context, controller, _) => TextButton(
              onPressed: controller.open,
              child: const Text('More'),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> pick(WidgetTester tester, String label) async {
    await tester.tap(find.text('More'));
    await pumpUi(tester);
    await tester.tap(find.text(label));
    await pumpUi(tester);
  }

  testWidgets('a pick closes the menu under what it opens', (tester) async {
    final picked = <String>[];
    await pumpMenu(
      tester,
      items: const [
        CatchMenuItem(value: 'edit', label: 'Edit'),
        CatchMenuItem(value: 'delete', label: 'Delete'),
      ],
      onSelected: (context, value) {
        picked.add(value);
        showDialog<void>(
          context: context,
          builder: (_) => const Text('What opens next'),
        );
      },
    );
    await pick(tester, 'Edit');

    expect(picked, ['edit']);
    expect(find.text('What opens next'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  for (final still in [false, true]) {
    testWidgets('a menu ${still ? 'stands at once' : 'fades in'} when the '
        'phone ${still ? 'moves less' : 'moves'}', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpMenu(
        tester,
        items: const [CatchMenuItem(value: 'edit', label: 'Edit')],
        onSelected: (_, _) {},
      );
      await tester.tap(find.text('More'));
      await tester.pump();
      await tester.pump();
      double shown() => tester
          .widget<Opacity>(
            find
                .ancestor(of: find.text('Edit'), matching: find.byType(Opacity))
                .last,
          )
          .opacity;
      expect(shown(), still ? 1 : 0);
      await tester.pump(CatchMotion.fast);
      expect(shown(), 1);
    });
  }

  testWidgets('at 200% no word of a menu is broken', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: CatchActionMenu<int>(
              tooltip: 'More actions',
              items: [
                CatchActionMenuItem(
                  value: 1,
                  label: 'Announcements only',
                  icon: CatchIcons.check,
                ),
              ],
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CatchActionMenu<int>));
    await pumpUi(tester);
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.text('Announcements only'),
        matching: find.byType(RichText),
      ),
    );
    const word = TextSelection(baseOffset: 0, extentOffset: 13);
    expect(text.getBoxesForSelection(word), hasLength(1));
    expect(text.didExceedMaxLines, isFalse);
  });

  group('an open menu stays beside its control', () {
    const window = Size(390, 844);
    const gap = CatchLayout.menuAnchorGap;
    const inset = CatchLayout.menuViewportInset;

    Future<({Rect control, Rect menu})> open(
      WidgetTester tester, {
      required int items,
      required double top,
      double keyboard = 0,
      double floatingBar = 0,
      double overlayLeft = 0,
    }) async {
      tester.view.physicalSize = window;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.reset);
      final page = CatchTabViewportScope(
        index: 0,
        bottomOverlayInset: floatingBar,
        bottomBarPlacement: CatchTabViewportScopePlacement.floating,
        child: Stack(
          children: [
            Positioned(
              top: top,
              left: 20,
              right: 20,
              height: 48,
              child: CatchMenu<int>.anchored(
                items: [
                  for (var item = 0; item < items; item++)
                    CatchMenuItem(value: item, label: 'Choice $item'),
                ],
                builder: (context, controller, _) => GestureDetector(
                  key: const ValueKey('control'),
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.open,
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Padding(
              padding: EdgeInsets.only(left: overlayLeft),
              child: Navigator(
                onGenerateRoute: (_) =>
                    MaterialPageRoute<void>(builder: (_) => page),
              ),
            ),
          ),
        ),
      );
      await pumpUi(tester);
      await tester.tap(find.byKey(const ValueKey('control')));
      await pumpUi(tester);
      return (
        control: tester.getRect(find.byKey(const ValueKey('control'))),
        menu: tester.getRect(
          find.byWidgetPredicate(
            (widget) => widget is CatchMenu<int> && widget.builder == null,
          ),
        ),
      );
    }

    testWidgets('under it when it fits, even with more room above', (
      tester,
    ) async {
      final placed = await open(tester, items: 2, top: 560);
      expect(placed.menu.top, placed.control.bottom + gap);
      expect(placed.menu.left, placed.control.left);
      expect(placed.menu.right, placed.control.right);
    });

    testWidgets('above it when it only fits there', (tester) async {
      final placed = await open(tester, items: 6, top: 560);
      expect(placed.menu.bottom, placed.control.top - gap);
      expect(placed.menu.top, greaterThanOrEqualTo(inset));
    });

    testWidgets('on the roomier side, scrolling, when it fits on neither', (
      tester,
    ) async {
      final placed = await open(tester, items: 30, top: 300);
      expect(placed.menu.top, placed.control.bottom + gap);
      expect(placed.menu.bottom, lessThanOrEqualTo(window.height - inset));
      await tester.dragUntilVisible(
        find.text('Choice 29'),
        find.text('Choice 3'),
        const Offset(0, -200),
      );
      expect(find.text('Choice 29'), findsOneWidget);
    });

    testWidgets('clear of the keyboard', (tester) async {
      final placed = await open(tester, items: 3, top: 420, keyboard: 336);
      expect(placed.menu.bottom, placed.control.top - gap);
    });

    testWidgets('clear of a floating tab bar', (tester) async {
      final placed = await open(tester, items: 2, top: 640, floatingBar: 96);
      expect(placed.menu.bottom, placed.control.top - gap);
    });

    testWidgets('where the page starts beside a rail', (tester) async {
      final placed = await open(tester, items: 2, top: 200, overlayLeft: 80);
      expect(placed.menu.top, placed.control.bottom + gap);
      expect(placed.menu.left, placed.control.left);
      expect(placed.menu.right, placed.control.right);
    });
  });

  group('a "…" menu', () {
    const window = Size(390, 844);

    /// A pushed page's bar with one "…" control, opened.
    Future<Rect> openFromBar(WidgetTester tester, Widget menu) async {
      tester.view.physicalSize = window;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            theme: CatchThemeMode.day,
            child: CatchScreen(
              topBar: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'Harbor quiz',
                back: const CatchTopBarBack(),
                actions: [menu],
              ),
              body: const Text('Body'),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(CatchIcons.more).hitTestable());
      await pumpUi(tester);
      return tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is CatchMenu<String> && widget.builder == null,
        ),
      );
    }

    const usable = Rect.fromLTRB(
      CatchLayout.menuViewportInset,
      0,
      390 - CatchLayout.menuViewportInset,
      844,
    );

    testWidgets('hangs from its control, inside the page', (tester) async {
      final menu = await openFromBar(
        tester,
        const CatchActionMenu<String>(
          tooltip: 'More',
          items: [CatchActionMenuItem(value: 'edit', label: 'Edit event')],
        ),
      );
      expect(menu.width, CatchLayout.actionMenuWidth);
      expect(menu.left, greaterThanOrEqualTo(usable.left));
      expect(menu.right, lessThanOrEqualTo(usable.right));
    });

    testWidgets('never runs off the page, whatever its control gives it', (
      tester,
    ) async {
      final menu = await openFromBar(
        tester,
        CatchMenu<String>.anchored(
          items: const [
            CatchMenuItem(
              value: 'edit',
              label: 'Edit event',
              sublabel:
                  'Change the time, the place, the price and what guests see '
                  'before they book.',
            ),
          ],
          builder: (_, controller, _) => CatchIconAction.toolbar(
            tooltip: 'More',
            icon: CatchIcons.more,
            onPressed: controller.open,
          ),
        ),
      );
      expect(menu.left, greaterThanOrEqualTo(usable.left));
      expect(menu.right, lessThanOrEqualTo(usable.right));
    });

    testWidgets('holds groups of five, with a line between them', (
      tester,
    ) async {
      CatchActionMenuItem<String> item(int i, {bool starts = false}) =>
          CatchActionMenuItem(
            value: '$i',
            label: 'Command $i',
            startsSection: starts,
          );
      await openFromBar(
        tester,
        CatchActionMenu<String>(
          tooltip: 'More',
          items: [
            for (var i = 0; i < 5; i++) item(i),
            item(5, starts: true),
            item(6),
          ],
        ),
      );
      expect(find.byType(CatchMenuRow<String>), findsNWidgets(7));
      expect(find.byType(CatchDivider), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchActionMenu<String>(
            tooltip: 'More',
            items: [for (var i = 0; i < 6; i++) item(i)],
          ),
        ),
      );
      expect(tester.takeException(), isAssertionError);
    });
  });

  group('a header has one "…"', () {
    const menu = CatchActionMenu<String>(
      tooltip: 'Event chat',
      items: [CatchActionMenuItem(value: 'close', label: 'Close')],
    );
    // A screen's own widget around its menu, as most are.
    final wrapped = Builder(
      builder: (_) => const CatchActionMenu<int>(
        tooltip: 'Table actions',
        items: [CatchActionMenuItem(value: 0, label: 'Leave')],
      ),
    );
    final twoMenus = isA<FlutterError>().having(
      (error) => error.message,
      'message',
      allOf(contains('2 "…" menus'), contains('Event chat, Table actions')),
    );

    Future<void> show(WidgetTester tester, Widget header) => tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          theme: CatchThemeMode.day,
          child: Scaffold(body: header),
        ),
      ),
    );

    testWidgets('in a top bar', (tester) async {
      CatchTopBar bar(List<Widget> actions) => CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: 'Harbor quiz',
        actions: actions,
      );
      await show(tester, bar(const [menu]));
      expect(tester.takeException(), isNull);
      await show(tester, bar([menu, wrapped]));
      expect(tester.takeException(), twoMenus);
    });

    testWidgets("in a pane's header", (tester) async {
      await show(
        tester,
        CatchPaneHeader(title: 'Harbor quiz', actions: [menu, wrapped]),
      );
      expect(tester.takeException(), twoMenus);
    });
  });

  testWidgets('Escape and a tap outside close the menu', (tester) async {
    const items = [CatchMenuItem(value: 'edit', label: 'Edit')];
    await pumpMenu(tester, items: items);
    await tester.tap(find.text('More'));
    await pumpUi(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpUi(tester);
    expect(find.text('Edit'), findsNothing);

    await tester.tap(find.text('More'));
    await pumpUi(tester);
    expect(find.text('Edit'), findsOneWidget);
    await tester.tapAt(const Offset(700, 500));
    await pumpUi(tester);
    expect(find.text('Edit'), findsNothing);
  });
}
