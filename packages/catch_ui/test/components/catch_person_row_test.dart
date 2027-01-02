import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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

final _chevron = find.byIcon(CatchIcons.disclosure);
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  testWidgets('opens the person, after a short value when there is one', (
    tester,
  ) async {
    var opened = 0;
    await _pump(tester, [
      CatchPersonRow(name: 'Asha Rao', value: '7:40', onTap: () => opened++),
    ]);
    await tester.tap(find.text('Asha Rao'));
    expect(opened, 1);
    expect(
      tester.getCenter(find.text('7:40')).dx,
      lessThan(tester.getCenter(_chevron).dx),
    );
  }, variant: _iOS);

  testWidgets('its action does not open the person and drops the chevron', (
    tester,
  ) async {
    final done = <String>[];
    await _pump(tester, [
      CatchPersonRow(
        name: 'Asha Rao',
        onTap: () => done.add('open'),
        action: CatchRowEndAction(
          label: 'Unblock',
          onPressed: () => done.add('unblock'),
        ),
      ),
    ]);
    await tester.tap(find.text('Unblock'));
    await tester.tap(find.text('Asha Rao'));
    expect(done, ['unblock', 'open']);
    expect(_chevron, findsNothing);
  }, variant: _iOS);

  testWidgets('with neither it is only to read', (tester) async {
    await _pump(tester, const [CatchPersonRow(name: 'Asha Rao')]);
    expect(_chevron, findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Asha Rao')),
      isNot(isSemantics(isButton: true)),
    );
  }, variant: _iOS);

  testWidgets('a person without a name says so, with an icon and no letters', (
    tester,
  ) async {
    await _pump(tester, const [
      CatchPersonRow(key: ValueKey('unknown'), name: null),
      CatchPersonRow(name: ' '),
      CatchPersonRow(name: 'Asha Rao'),
    ]);
    expect(find.text('No name'), findsNWidgets(2));
    expect(find.byIcon(CatchIcons.person), findsNWidgets(2));
    expect(find.text('NN'), findsNothing);
    expect(
      tester
          .getTopLeft(
            find.descendant(
              of: find.byKey(const ValueKey('unknown')),
              matching: find.text('No name'),
            ),
          )
          .dx,
      tester.getTopLeft(find.text('Asha Rao')).dx,
    );
  });

  testWidgets('picking: the row and its checkbox change one person', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final picks = <bool>[];
    Widget person(ValueChanged<bool>? onChanged) => CatchPersonRow.pick(
      name: 'Asha Rao',
      support: '6 nights',
      selected: true,
      onChanged: onChanged,
    );
    await _pump(tester, [person(picks.add)]);
    await tester.tap(find.text('Asha Rao'));
    await tester.tapAt(tester.getCenter(find.byType(Checkbox)));
    expect(picks, [false, false]);
    expect(_chevron, findsNothing);
    final node = find.semantics.byLabel('Asha Rao, 6 nights');
    expect(
      node.evaluate().single,
      isSemantics(
        hasCheckedState: true,
        isChecked: true,
        hasTapAction: true,
        isButton: false,
      ),
    );
    expect(find.semantics.byLabel('Asha Rao'), findsNothing);

    await _pump(tester, [person(null)]);
    await tester.tap(find.text('Asha Rao'));
    expect(picks, hasLength(2));
    handle.dispose();
  }, variant: _iOS);

  testWidgets('picking: the box ends where the line ends, and keys press the '
      'row', (tester) async {
    final picks = <bool>[];
    await _pump(tester, [
      for (final name in ['Asha Rao', 'Dev Shah'])
        CatchPersonRow.pick(
          key: ValueKey(name),
          name: name,
          selected: false,
          onChanged: picks.add,
        ),
    ]);
    final box = find.descendant(
      of: find.byKey(const ValueKey('Asha Rao')),
      matching: find.byType(Checkbox),
    );
    expect(
      tester.getCenter(box).dx + Checkbox.width / 2,
      moreOrLessEquals(
        tester.getRect(find.byType(CatchRowDividerLayout)).right,
        epsilon: 1,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(picks, [true]);
  }, variant: _iOS);

  testWidgets('a person, a switch and a fact show long words whole', (
    tester,
  ) async {
    final long = List.filled(40, 'words').join(' ');
    await _pump(tester, [
      CatchPersonRow(name: 'Asha Rao', support: long),
      CatchSettingRow(title: long, value: true, onChanged: (_) {}),
      CatchFactRow(label: long, value: 'Yes'),
    ]);
    final texts = tester.renderObjectList<RenderParagraph>(find.text(long));
    expect(texts, hasLength(3));
    for (final text in texts) {
      expect(text.didExceedMaxLines, isFalse);
    }
  });

  testWidgets('every row of a list has the same picture size and text edge', (
    tester,
  ) async {
    await _pump(tester, const [
      CatchPersonRow(name: 'Asha Rao'),
      CatchPersonRow(name: 'Dev Shah', support: '6 nights'),
    ]);
    final sizes = tester
        .widgetList<CatchAvatar>(find.byType(CatchAvatar))
        .map((avatar) => avatar.size)
        .toSet();
    expect(sizes, {CatchAvatarSize.md.extent});
    expect(
      tester.getTopLeft(find.text('Asha Rao')).dx,
      tester.getTopLeft(find.text('Dev Shah')).dx,
    );
  });

  testWidgets('a person has two things to do, each with its own button', (
    tester,
  ) async {
    final done = <String>[];
    await _pump(tester, [
      CatchPersonRow(
        name: 'Kavya Nair',
        support: 'Left the second bar at 9:40 PM',
        action: CatchRowEndAction(
          label: 'Back',
          onPressed: () => done.add('back'),
        ),
        secondAction: CatchRowEndAction(
          label: 'Call',
          onPressed: () => done.add('call'),
        ),
      ),
    ]);
    await tester.tap(find.text('Back'));
    await tester.tap(find.text('Call'));
    expect(done, ['back', 'call']);
    expect(
      tester.getTopLeft(find.text('Call')).dy,
      greaterThan(
        tester.getBottomLeft(find.text('Left the second bar at 9:40 PM')).dy,
      ),
    );
  });

  testWidgets('pressing the second button while it is busy does not open the '
      'person', (tester) async {
    var opened = 0;
    await _pump(tester, [
      CatchPersonRow(
        name: 'Kavya Nair',
        onTap: () => opened++,
        action: CatchRowEndAction(label: 'Back', onPressed: () {}),
        secondAction: CatchRowEndAction(
          label: 'Call',
          busy: true,
          onPressed: () {},
        ),
      ),
    ]);
    await tester.tap(find.widgetWithText(CatchButton, 'Call'));
    await tester.pump();
    expect(opened, 0);
  });
}
