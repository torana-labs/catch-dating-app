import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The rules every list in the apps follows: one line for a title and its
/// value, two sizes, and headings and lines that start where the text does.
Future<void> _pump(WidgetTester tester, Widget child, {double width = 350}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchRoot(
            register: CatchRegister.quiet,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );

CatchIndexRow _row(
  String title, {
  String? subtitle,
  String? value,
  String? detail,
  IconData? icon,
}) => CatchIndexRow(
  title: title,
  subtitle: subtitle,
  icon: icon,
  onTap: () {},
  end: value == null
      ? const CatchRowEnd.opens()
      : CatchRowEnd.value(value, detail: detail),
);

double _size(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!.fontSize!;

/// Host on Android sets its lists another way; `catch_section_surface_test.dart`
/// covers it.
final _iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Where a row's text and a heading's link end: the box's inset from its side.
const _end = 350 - CatchSectionSurface.inset;

void main() {
  testWidgets('a value shares its title line, size and chevron line', (
    tester,
  ) async {
    await _pump(
      tester,
      _row('Team', subtitle: 'What each person can do', value: '2 people'),
    );
    final title = tester.getRect(find.text('Team'));
    final value = tester.getRect(find.text('2 people'));
    expect(value.top, moreOrLessEquals(title.top, epsilon: 0.5));
    expect(_size(tester, '2 people'), _size(tester, 'Team'));
    expect(_size(tester, 'What each person can do'), lessThan(17));
    expect(
      tester.getCenter(find.byType(CatchDisclosureIcon)).dy,
      moreOrLessEquals(title.center.dy, epsilon: 0.5),
    );
    expect(tester.getRect(find.byType(CatchDisclosureIcon)).right, _end);
  }, variant: _iPhone);

  testWidgets('a detail ends the second line, not a third', (tester) async {
    await _pump(
      tester,
      _row('Dinner', subtitle: '14 booked', value: 'Full', detail: '4 wait'),
    );
    expect(
      tester.getRect(find.text('4 wait')).top,
      moreOrLessEquals(
        tester.getRect(find.text('14 booked')).top,
        epsilon: 0.5,
      ),
    );
  }, variant: _iPhone);

  testWidgets('a value drops before it wraps its title', (tester) async {
    await _pump(
      tester,
      _row('A long name for one event', value: 'Live in 45 days'),
      width: 500,
    );
    final title = tester.getRect(find.text('A long name for one event'));
    expect(title.height, lessThan(30));
    expect(
      tester.getRect(find.text('Live in 45 days')).top,
      greaterThanOrEqualTo(title.bottom),
    );
  }, variant: _iPhone);

  testWidgets('a line starts where the text of the rows does', (tester) async {
    await _pump(
      tester,
      CatchSection(
        children: [
          _row('Guest list', icon: CatchIcons.download),
          _row('Payments', icon: CatchIcons.download),
        ],
      ),
    );
    final divider = tester.renderObject<RenderCatchRowDivider>(
      find.byType(CatchRowDividerLayout),
    );
    expect(
      divider.localToGlobal(Offset(divider.inset, 0)).dx,
      tester.getRect(find.text('Guest list')).left,
    );
  }, variant: _iPhone);

  testWidgets('a menu heading lines up with the text in its box', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        title: 'Money',
        container: CatchSectionVariant.menu,
        children: [_row('Sales'), _row('Getting paid')],
      ),
    );
    expect(
      tester.getRect(find.text('Money')).left,
      tester.getRect(find.text('Sales')).left,
    );
    expect(tester.getRect(find.text('Money')).left, greaterThan(0));
  }, variant: _iPhone);

  testWidgets('a heading sits as close to rows as to a box', (tester) async {
    Future<double> gapTo(Widget first, Finder at) async {
      await _pump(
        tester,
        CatchSection(
          title: 'Heading',
          dividers: CatchSectionPlacement.none,
          children: [first],
        ),
      );
      return tester.getRect(at).top -
          tester.getRect(find.text('Heading')).bottom;
    }

    final rows = await gapTo(_row('Sales'), find.byType(CatchSectionSurface));
    final box = await gapTo(
      const SizedBox(key: Key('box'), height: 40),
      find.byKey(const Key('box')),
    );
    expect(rows, CatchSpacing.s2);
    expect(box, CatchSpacing.s2);
  }, variant: _iPhone);

  testWidgets('a link that goes somewhere is gray with a chevron; one that '
      'acts here is ink', (tester) async {
    Color color() => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: find.text('Go'), matching: find.byType(RichText)),
        )
        .text
        .style!
        .color!;
    await _pump(
      tester,
      CatchSection(
        title: 'This week',
        action: CatchSectionAction.opens(label: 'Go', onPressed: () {}),
        children: [_row('Supper')],
      ),
    );
    expect(find.byType(CatchDisclosureIcon), findsNWidgets(2));
    expect(color(), CatchTokens.light.ink2);
    await _pump(
      tester,
      CatchSection(
        title: 'This week',
        action: CatchSectionAction(label: 'Go', onPressed: () {}),
        children: [_row('Supper')],
      ),
    );
    expect(find.byType(CatchDisclosureIcon), findsOneWidget);
    expect(color(), CatchTokens.light.ink);
  }, variant: _iPhone);

  testWidgets('a long link drops under its title instead of running out', (
    tester,
  ) async {
    for (final (title, label, beside) in [
      ('Money', 'All payments', true),
      ('What happens after the last answer', 'Change it', true),
      ('What happens next', 'Change what happens next', false),
    ]) {
      await _pump(
        tester,
        CatchSection(
          title: title,
          action: CatchSectionAction(label: label, onPressed: () {}),
          children: [_row('Supper')],
        ),
      );
      expect(tester.takeException(), isNull, reason: title);
      final heading = tester.getRect(find.text(title));
      final link = tester.getRect(find.text(label));
      expect(link.right, lessThanOrEqualTo(350), reason: title);
      if (beside) {
        expect(link.right, _end, reason: title);
        expect(link.top, lessThan(heading.bottom), reason: title);
      } else {
        expect(link.left, heading.left, reason: title);
        expect(link.top, greaterThanOrEqualTo(heading.bottom), reason: title);
      }
    }
  }, variant: _iPhone);
}
