import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

/// The two ends of a row's box, 4 px in from each side.
Future<void> _tapEnds(WidgetTester tester, Finder row) async {
  final box = tester.getRect(
    find.ancestor(of: row, matching: find.byType(CatchSectionSurface)).first,
  );
  final y = tester.getRect(row).center.dy;
  await tester.tapAt(Offset(box.left + 4, y));
  await tester.tapAt(Offset(box.right - 4, y));
  await tester.pump();
}

Future<void> _pump(
  WidgetTester tester,
  List<Widget> rows, {
  TextDirection direction = TextDirection.ltr,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Directionality(
      textDirection: direction,
      child: CatchRoot(
        child: CatchScreen(
          body: CatchPageBody.screen(
            child: CatchSection(title: 'Money', children: rows),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('a tap at either end of its box opens that row', (tester) async {
    for (final direction in TextDirection.values) {
      final opened = <String>[];
      await _pump(tester, direction: direction, [
        for (final title in const ['Sales', 'Getting paid'])
          CatchLinkRow(title: title, onTap: () => opened.add(title)),
      ]);
      await _tapEnds(tester, find.widgetWithText(CatchLinkRow, 'Sales'));
      await _tapEnds(tester, find.widgetWithText(CatchLinkRow, 'Getting paid'));
      expect(opened, ['Sales', 'Sales', 'Getting paid', 'Getting paid']);
    }
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('beside a button the row opens, and a row to read does nothing', (
    tester,
  ) async {
    final done = <String>[];
    await _pump(tester, [
      CatchPersonRow(
        name: 'Dev Patel',
        onTap: () => done.add('opened'),
        action: CatchRowEndAction(
          label: 'Remove',
          onPressed: () => done.add('removed'),
        ),
      ),
      CatchPersonRow(
        name: 'Asha Rao',
        action: CatchRowEndAction(
          label: 'Remove',
          onPressed: () => done.add('removed'),
        ),
      ),
    ]);
    await _tapEnds(tester, find.widgetWithText(CatchPersonRow, 'Dev Patel'));
    await _tapEnds(tester, find.widgetWithText(CatchPersonRow, 'Asha Rao'));
    expect(done, ['opened', 'opened']);
  });

  testWidgets('a press at the edge lights the row', (tester) async {
    await _pump(tester, [CatchLinkRow(title: 'Sales', onTap: () {})]);
    final box = tester.getRect(find.byType(CatchSectionSurface));
    final gesture = await tester.startGesture(
      box.centerLeft + const Offset(4, 0),
    );
    await pumpUiFor(tester, const Duration(milliseconds: 200));
    final band = find.byKey(CatchRowPressSurface.overlayKey);
    expect(
      (tester.widget<DecoratedBox>(band).decoration as BoxDecoration).color,
      isNot(Colors.transparent),
    );
    expect(tester.getRect(band).width, box.width);
    await gesture.up();
  });

  testWidgets('a link row that is opening takes no second tap', (tester) async {
    await _pump(tester, [
      CatchLinkRow(
        title: 'Sales',
        busy: true,
        onTap: () => fail('It is opening already.'),
      ),
    ]);
    await tester.tapAt(tester.getCenter(find.text('Sales')));
    await _tapEnds(tester, find.byType(CatchLinkRow));
  });

  testWidgets('a row under the mouse is not left lit once it is opening', (
    tester,
  ) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    Future<Color?> shade({required bool busy}) async {
      await _pump(tester, [
        CatchLinkRow(title: 'Sales', busy: busy, onTap: () {}),
      ]);
      await tester.pump();
      return (tester
                  .widget<DecoratedBox>(
                    find.byKey(CatchRowPressSurface.overlayKey),
                  )
                  .decoration
              as BoxDecoration)
          .color;
    }

    await shade(busy: false);
    await mouse.moveTo(tester.getCenter(find.byType(CatchLinkRow)));
    expect(await shade(busy: false), isNot(Colors.transparent));
    expect(await shade(busy: true), Colors.transparent);
    await mouse.moveTo(Offset.zero);
    expect(await shade(busy: false), Colors.transparent);
  });
}
