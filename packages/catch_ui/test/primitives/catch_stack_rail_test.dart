import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

const _rail = Key('rail');
const _page = Key('page');

Future<void> _pump(
  WidgetTester tester, {
  required CatchWindowSize size,
  required CatchStackSize width,
  CatchStackPlacement side = CatchStackPlacement.end,
}) async {
  const rail = SizedBox(key: _rail, height: 40, width: 120);
  const page = SizedBox(key: _page, height: 80);
  tester.view.physicalSize = const Size(1200, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 1200,
          child: CatchRoot(
            size: size,
            child: CatchStack(
              direction: CatchStackDirection.row,
              railWidth: width,
              railSide: side,
              collapseBelow: CatchWindowSize.expanded,
              gap: CatchStackGap.g16,
              children: side == CatchStackPlacement.start
                  ? const [rail, page]
                  : const [page, rail],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final (width, extent) in [
    (CatchStackSize.narrow, GeneratedCatchLayoutTokens.stackRailNarrow),
    (CatchStackSize.wide, GeneratedCatchLayoutTokens.stackRailWide),
    (CatchStackSize.sidebar, GeneratedCatchLayoutTokens.sidebar),
  ]) {
    for (final side in CatchStackPlacement.values) {
      testWidgets('a ${width.name} rail on the ${side.name} keeps $extent px', (
        tester,
      ) async {
        await _pump(
          tester,
          size: CatchWindowSize.expanded,
          width: width,
          side: side,
        );

        final rail = tester.getRect(find.byKey(_rail));
        final page = tester.getRect(find.byKey(_page));
        expect(rail.width, extent);
        expect(page.width, 1200 - extent - 16);
        expect(rail.top, page.top);
        if (side == CatchStackPlacement.start) {
          expect(rail.left, 0);
          expect(page.left, extent + 16);
        } else {
          expect(page.left, 0);
          expect(rail.left, 1200 - extent);
        }
      });
    }
  }

  testWidgets('words without a box stand 16 from the button beside them', (
    tester,
  ) async {
    Future<double> between(
      CatchButtonVariant second, {
      bool wrap = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                child: CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  wrap: wrap,
                  children: [
                    CatchButton(key: _page, label: 'Save', onPressed: () {}),
                    CatchButton(
                      key: _rail,
                      label: 'Discard',
                      onPressed: () {},
                      variant: second,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getRect(find.text('Discard')).center.dy,
        tester.getRect(find.text('Save')).center.dy,
      );
      return tester.getRect(find.byKey(_rail)).left -
          tester.getRect(find.byKey(_page)).right;
    }

    expect(await between(CatchButtonVariant.secondary), 8);
    expect(await between(CatchButtonVariant.quiet), 16);
    expect(await between(CatchButtonVariant.quiet, wrap: true), 16);
  });

  testWidgets('only the words in a row stand further apart', (tester) async {
    const keys = [Key('sort'), Key('filters'), Key('clear'), Key('chip')];
    Future<void> show(double width) => tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: CatchToolRow(
                children: [
                  CatchToolButton(
                    key: keys[0],
                    label: 'Sort',
                    onPressed: () {},
                  ),
                  CatchToolButton(
                    key: keys[1],
                    label: 'Show',
                    onPressed: () {},
                  ),
                  CatchButton(
                    key: keys[2],
                    label: 'Clear',
                    variant: CatchButtonVariant.quiet,
                    onPressed: () {},
                  ),
                  SizedBox(key: keys[3], width: 50, height: 36),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await show(700);
    final wide = [for (final key in keys) tester.getRect(find.byKey(key))];
    expect(wide[1].left - wide[0].right, 8);
    expect(wide[2].left - wide[1].right, 16);
    expect(wide[3].left - wide[2].right, 16);

    // Words that go on to the next line start where the row does.
    await show(wide[1].right + 20);
    final clear = tester.getRect(find.byKey(keys[2]));
    expect(clear.top, greaterThan(wide[0].top));
    expect(clear.left, wide[0].left);
  });

  testWidgets('a fit rail keeps its own width and centres the row', (
    tester,
  ) async {
    await _pump(
      tester,
      size: CatchWindowSize.expanded,
      width: CatchStackSize.fit,
    );

    final rail = tester.getRect(find.byKey(_rail));
    final page = tester.getRect(find.byKey(_page));
    expect(rail.width, 120);
    expect(page.width, 1200 - 120 - 16);
    expect(rail.center.dy, page.center.dy);
  });

  for (final side in CatchStackPlacement.values) {
    testWidgets('a collapsed ${side.name} rail stacks in child order', (
      tester,
    ) async {
      await _pump(
        tester,
        size: CatchWindowSize.medium,
        width: CatchStackSize.wide,
        side: side,
      );

      final rail = tester.getRect(find.byKey(_rail));
      final page = tester.getRect(find.byKey(_page));
      expect(rail.left, page.left);
      if (side == CatchStackPlacement.start) {
        expect(page.top, rail.bottom + 16);
      } else {
        expect(rail.top, page.bottom + 16);
      }
    });
  }

  for (final (width, sideBySide) in [(308.0, true), (306.0, false)]) {
    testWidgets('an equal row of 150 shares in $width is '
        '${sideBySide ? 'a row' : 'stacked'}', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: width,
              child: const CatchRoot(
                size: CatchWindowSize.compact,
                child: CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  equal: true,
                  minShare: 150,
                  children: [
                    SizedBox(key: _page, height: 40),
                    SizedBox(key: _rail, height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      final first = tester.getRect(find.byKey(_page));
      final second = tester.getRect(find.byKey(_rail));
      expect(first.width, sideBySide ? 150 : width);
      expect(second.width, first.width);
      expect(first.top == second.top, sideBySide);
      if (!sideBySide) expect(second.top - first.bottom, 8);
    });
  }
}
