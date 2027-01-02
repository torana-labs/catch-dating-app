import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 600);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 600),
          textScaler: TextScaler.linear(scale),
        ),
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: Padding(padding: const EdgeInsets.all(40), child: child),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a section action being done keeps its place and takes no taps', (
    tester,
  ) async {
    var taps = 0;
    for (final scale in [1.0, 2.0]) {
      Future<Rect> show({required bool busy}) async {
        await _pump(
          tester,
          CatchSection(
            title: 'Plans',
            action: CatchSectionAction(
              label: 'Refresh',
              busy: busy,
              onPressed: () => taps++,
            ),
            children: const [SizedBox(height: 20)],
          ),
          scale: scale,
        );
        return tester.getRect(find.byType(CatchButton));
      }

      final resting = await show(busy: false);
      expect(await show(busy: true), resting, reason: '$scale');
      await tester.tap(find.byType(CatchButton));
      expect(taps, 0);
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('a note stands under a title that has an action, at $scale', (
      tester,
    ) async {
      await _pump(
        tester,
        CatchSection(
          title: 'New tables',
          note: 'Only you can see this.',
          action: CatchSectionAction(label: 'Shuffle', onPressed: () {}),
          children: const [SizedBox(height: 20)],
        ),
        scale: scale,
      );
      final title = tester.getRect(find.text('New tables'));
      final note = tester.getRect(find.text('Only you can see this.'));
      expect(find.text('Shuffle'), findsOneWidget);
      expect(note.top, greaterThanOrEqualTo(title.bottom));
      expect(note.left, title.left);
    });
  }

  testWidgets(
    'a section action hangs on the title line and keeps its whole target',
    (tester) async {
      var taps = 0;
      await _pump(
        tester,
        Column(
          children: [
            // Room above the section, as the gap between sections gives it.
            const SizedBox(height: 40),
            CatchSection(
              key: const Key('with'),
              title: 'Plans',
              action: CatchSectionAction(label: 'New', onPressed: () => taps++),
              children: const [SizedBox(height: 20)],
            ),
            CatchSection(
              key: const Key('without'),
              title: 'Week',
              children: const [SizedBox(height: 20)],
            ),
          ],
        ),
      );
      // The action does not push its title down or make its section taller.
      final withTitle = tester.getRect(find.text('Plans'));
      expect(
        withTitle.top,
        tester.getTopLeft(find.byKey(const Key('with'))).dy,
      );
      expect(
        tester.getSize(find.byKey(const Key('with'))).height,
        tester.getSize(find.byKey(const Key('without'))).height,
      );
      // Its 48 px target still answers above and below the title line, down
      // to the box under it.
      final button = tester.getRect(find.byType(CatchButton));
      expect(button.height, greaterThanOrEqualTo(48));
      await tester.tapAt(Offset(button.center.dx, button.top + 2));
      await tester.tapAt(Offset(button.center.dx, withTitle.bottom + 6));
      expect(taps, 2);
      // Its label ends at the box's margin, in line with the rows under
      // it, and the target is still as wide as a small button's.
      final section = tester.getRect(find.byKey(const Key('with')));
      final label = tester.getRect(find.text('New'));
      expect(label.right, section.right - CatchSpacing.s4);
      expect(button.right, label.right);
      expect(
        button.width,
        greaterThanOrEqualTo(label.width + CatchSpacing.s3 * 2),
      );
    },
  );

  testWidgets('at large text the action drops under the title, flush with it', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        title: 'Programmes',
        action: CatchSectionAction(label: 'New programme', onPressed: () {}),
        children: const [SizedBox(height: 20)],
      ),
      scale: 2,
    );
    final title = tester.getRect(find.text('Programmes'));
    final label = tester.getRect(find.text('New programme'));
    expect(label.top, greaterThan(title.bottom));
    expect(label.left, title.left);
  });

  testWidgets('links are ink and facts are grey, all in one size', (
    tester,
  ) async {
    const opens = 'All 14';
    const acts = 'New';
    const fact = '3 of 4';
    await _pump(
      tester,
      Column(
        children: [
          for (final action in [
            CatchSectionAction.opens(label: opens, onPressed: () {}),
            CatchSectionAction(label: acts, onPressed: () {}),
            const CatchSectionAction.fact(fact),
          ])
            CatchSection(
              title: 'Plans',
              action: action,
              children: const [SizedBox(height: 20)],
            ),
        ],
      ),
    );
    TextStyle style(String label) => tester
        .widget<RichText>(
          find.descendant(
            of: find.text(label),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    final tokens = CatchTokens.of(tester.element(find.text(fact)));
    expect(style(opens).color, tokens.ink);
    expect(style(acts).color, tokens.ink);
    expect(style(fact).color, tokens.ink2);
    expect({
      for (final label in [opens, acts, fact])
        (style(label).fontSize, style(label).fontWeight),
    }, hasLength(1));
    // Only the first opens something, and the fact takes no tap.
    expect(find.byType(CatchDisclosureIcon), findsOneWidget);
    expect(find.byType(CatchButton), findsNWidgets(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a note is a fact', (tester) async {
    const note = CatchSection(
      title: 'Plans',
      note: '3 before doors',
      children: [SizedBox(height: 20)],
    );
    await _pump(tester, note);
    final asNote = tester.getRect(find.text('3 before doors'));
    await _pump(
      tester,
      const CatchSection(
        title: 'Plans',
        action: CatchSectionAction.fact('3 before doors'),
        children: [SizedBox(height: 20)],
      ),
    );
    expect(tester.getRect(find.text('3 before doors')), asNote);
  });
}
