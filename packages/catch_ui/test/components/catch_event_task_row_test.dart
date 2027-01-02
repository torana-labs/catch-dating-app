import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, List<Widget> rows) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(
      body: CatchRoot(
        theme: CatchThemeMode.day,
        child: SingleChildScrollView(child: CatchSection(children: rows)),
      ),
    ),
  ),
);

const _sunday = CatchIndexRowDate(day: 'Sun', date: '4');
final _chevron = find.byIcon(CatchIcons.disclosure);
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  group('CatchEventRow', () {
    testWidgets('opens on tap and ends in its status and a chevron', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, [
        CatchEventRow(
          title: 'Morning run',
          date: _sunday,
          status: 'Full',
          onTap: () => opened++,
        ),
      ]);
      await tester.tap(find.text('Morning run'));
      expect(opened, 1);
      expect(
        tester.getCenter(find.text('Full')).dx,
        lessThan(tester.getCenter(_chevron).dx),
      );
    }, variant: _iOS);

    testWidgets('has no chevron when it opens nothing', (tester) async {
      await _pump(tester, const [
        CatchEventRow(title: 'Morning run', date: _sunday, onTap: null),
      ]);
      expect(_chevron, findsNothing);
    }, variant: _iOS);
  });

  group('CatchTaskRow', () {
    testWidgets('opens on tap, and keeps its chevron while it cannot', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, [
        CatchTaskRow(title: 'Two refunds', onTap: () => opened++),
      ]);
      await tester.tap(find.text('Two refunds'));
      expect(opened, 1);
      await _pump(tester, const [CatchTaskRow(title: 'Refunds', onTap: null)]);
      expect(_chevron, findsOneWidget);
    }, variant: _iOS);

    testWidgets('with an action only the button acts, and nothing opens', (
      tester,
    ) async {
      var sent = 0;
      await _pump(tester, [
        CatchTaskRow.action(
          title: 'Photos are ready',
          tone: CatchIndexRowTone.info,
          action: CatchRowEndAction(label: 'Send', onPressed: () => sent++),
        ),
      ]);
      await tester.tap(find.text('Photos are ready'));
      expect(sent, 0);
      await tester.tap(find.text('Send'));
      expect(sent, 1);
      expect(_chevron, findsNothing);
    }, variant: _iOS);

    testWidgets('never cuts what it is or why it waits', (tester) async {
      const title =
          'Give back the tickets of the guests who paid for one place twice';
      const support =
          'Three guests paid twice when the door list was read again, so each '
          'of them is owed one ticket back before the end of the week.';
      await _pump(tester, [
        SizedBox(
          width: 240,
          child: CatchTaskRow(title: title, support: support, onTap: () {}),
        ),
      ]);
      for (final text in [title, support]) {
        expect(
          tester
              .renderObject<RenderParagraph>(find.text(text))
              .didExceedMaxLines,
          isFalse,
        );
      }
    });
  });
}
