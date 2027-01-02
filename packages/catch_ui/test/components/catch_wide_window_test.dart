import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

    draft.value = draft.value.copyWith(
      composing: const TextRange(start: 8, end: 13),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, isEmpty);

    draft.value = draft.value.copyWith(composing: TextRange.empty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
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
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsNothing);
  });
}
