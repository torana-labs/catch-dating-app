import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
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

  testWidgets('an item with its own action closes the menu too', (
    tester,
  ) async {
    final picked = <String>[];
    await pumpMenu(
      tester,
      items: [
        CatchMenuItem(value: 'edit', label: 'Edit', onSelected: picked.add),
        const CatchMenuItem(value: 'delete', label: 'Delete'),
      ],
    );
    await pick(tester, 'Edit');

    expect(picked, ['edit']);
    expect(find.text('Delete'), findsNothing);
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
