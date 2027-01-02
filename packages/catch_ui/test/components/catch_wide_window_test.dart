import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

/// What a laptop's window, its mouse and its keys ask of the kit.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: CatchRoot(child: Scaffold(body: child)),
      ),
    );
  }

  const content = Key('content');
  for (final (name, sheet) in [
    (
      'floating',
      const CatchSheet.contained(
        scrim: false,
        child: SizedBox(key: content, height: 40, width: double.infinity),
      ),
    ),
    (
      'docked',
      const CatchSheet.contained(
        child: SizedBox(key: content, height: 40, width: double.infinity),
      ),
    ),
    (
      'page',
      const CatchSheet.page(
        title: 'Profile',
        child: SizedBox(key: content, width: double.infinity),
      ),
    ),
  ]) {
    testWidgets('a $name sheet keeps to 600 in the middle', (tester) async {
      await pump(
        tester,
        Align(alignment: Alignment.bottomCenter, child: sheet),
      );
      final rect = tester.getRect(find.byKey(content));
      expect(rect.width, lessThanOrEqualTo(600));
      expect(rect.width, greaterThan(500));
      expect(rect.center.dx, 720);
    });
  }

  testWidgets('beside a quiet one, the main action ends at the card edge', (
    tester,
  ) async {
    await pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 900,
          child: CatchActionRow(
            primary: CatchDockAction(label: 'Invite all', onPressed: () {}),
            secondary: CatchDockAction(label: 'Choose', onPressed: () {}),
          ),
        ),
      ),
    );
    final main = tester.getRect(find.widgetWithText(CatchButton, 'Invite all'));
    expect(main.right, 900);
    expect(main.width, lessThan(300));
  });

  testWidgets('Enter sends, and not while a word is being composed', (
    tester,
  ) async {
    final sent = <String>[];
    final draft = TextEditingController();
    addTearDown(draft.dispose);
    await pump(
      tester,
      Align(
        alignment: Alignment.bottomCenter,
        child: CatchComposerInput(
          placeholder: 'Message',
          sendLabel: 'Send',
          controller: draft,
          onSend: sent.add,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'See you there');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(sent, isEmpty);
    expect(draft.text, 'See you there\n');

    draft.value = draft.value.copyWith(
      composing: const TextRange(start: 8, end: 13),
    );
    // Left to the keyboard, which picks the word with it.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
    expect(sent, isEmpty);

    draft.value = draft.value.copyWith(composing: TextRange.empty);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
    expect(sent, ['See you there']);
    expect(draft.text, isEmpty);
  });

  testWidgets('Escape closes a sheet', (tester) async {
    await pump(
      tester,
      Builder(
        builder: (context) => CatchButton(
          label: 'Open',
          onPressed: () => showCatchBottomSheet<void>(
            context: context,
            builder: (_) =>
                const CatchSheet.sections([Text('Inside')], title: 'Edit'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.text('Inside'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpUi(tester);
    expect(find.text('Inside'), findsNothing);
  });

  testWidgets('a page is one column with its bar and its dock', (tester) async {
    for (final (width, start) in [
      (1024.0, 48.0),
      (1440.0, 180.0),
      (1920.0, 420.0),
    ]) {
      await pump(
        tester,
        CatchScreen(
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: 'Sales',
            back: CatchTopBarBack(onPressed: () {}),
          ),
          body: const CatchPageBody.sections([
            SizedBox(key: content, height: 40, width: double.infinity),
            CatchComposerInput(placeholder: 'Try it', sendLabel: 'Send'),
          ]),
          dock: CatchDock(
            primary: CatchDockAction(label: 'Save', onPressed: () {}),
          ),
        ),
      );
      tester.view.physicalSize = Size(width, 900);
      await pumpUi(tester);
      final page = tester.getRect(find.byKey(content));
      expect(page.left, start);
      expect(page.right, width - start);
      expect(
        tester.getRect(find.byType(CatchTopBarBackAction)).left,
        closeTo(start, 8),
      );
      final dock = tester.getRect(find.widgetWithText(CatchButton, 'Save'));
      expect(dock.center.dx, width / 2);
      expect(dock.left, greaterThanOrEqualTo(start));
      // A message field inside the page adds no sides of its own.
      expect(
        tester.getRect(find.byType(CatchComposerInput)).left,
        tester.getRect(find.byType(TextField)).left,
      );
    }
  });

  testWidgets('a list and its detail use the whole window, with their bar', (
    tester,
  ) async {
    await pump(
      tester,
      CatchScreen.fixed(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Messages',
          action: CatchTopBarAction(label: 'New', onPressed: () {}),
        ),
        body: const CatchPaneLayout(
          pattern: CatchPaneLayoutMode.listDetail,
          children: [
            SizedBox(),
            CatchPageBody.sections([
              SizedBox(key: content, height: 40, width: double.infinity),
            ]),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(tester.getRect(find.byKey(content)).left, 360 + 48);
    expect(tester.getRect(find.byKey(content)).right, 1440 - 48);
    expect(tester.getRect(find.text('New')).right, greaterThan(1340));
  });

  testWidgets('the bar stays in place between a list and a page', (
    tester,
  ) async {
    Widget screen(int view) => CatchViewScreen<int>(
      topBar: const CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'People',
      ),
      label: 'Views',
      selected: view,
      onSelected: (_) {},
      views: const [
        CatchScreenView.fixed(
          value: 0,
          label: 'List',
          body: CatchPaneLayout(
            pattern: CatchPaneLayoutMode.listDetail,
            children: [SizedBox(), SizedBox()],
          ),
        ),
        CatchScreenView(
          value: 1,
          label: 'Forms',
          body: CatchPageBody.sections([SizedBox(height: 40)]),
        ),
      ],
    );
    double title() => tester.getTopLeft(find.text('People')).dx;
    await pump(tester, screen(0));
    await pumpUi(tester);
    final beside = title();
    await pump(tester, screen(1));
    await pumpUi(tester);
    expect(title() - beside, lessThanOrEqualTo(28));
  });
}
