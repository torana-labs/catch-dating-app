import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _width = 393.0;

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(_width, 852);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(theme: CatchThemeMode.night, child: child),
    ),
  );
  await tester.pump();
}

Widget _row({bool selected = false, String key = 'row'}) => CatchIndexRow(
  key: ValueKey<String>(key),
  title: 'Your plans',
  subtitle: 'Nothing booked yet',
  selected: selected,
  onTap: () {},
  end: const CatchRowEnd.opens(),
);

Finder get _band => find.descendant(
  of: find.byKey(const ValueKey<String>('row')),
  matching: find.byKey(CatchRowPressSurface.overlayKey),
);

BoxDecoration _bandDecoration(WidgetTester tester) =>
    tester.widget<DecoratedBox>(_band).decoration as BoxDecoration;

void main() {
  testWidgets('a pressed row on a page fills its box from side to side', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen(
        body: CatchPageBody.screen(
          child: CatchSection(
            children: [
              _row(),
              _row(key: 'next'),
            ],
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byKey(const ValueKey('row')));
    final box = tester.getRect(find.byType(CatchSectionSurface));
    // The text keeps the box's margin.
    expect(row.left, greaterThan(box.left));

    final gesture = await tester.startGesture(row.center);
    await tester.pump();

    final band = tester.getRect(_band);
    expect(band.left, box.left);
    expect(band.right, box.right);
    expect(band.top, row.top);
    expect(band.bottom, row.bottom);
    expect(_bandDecoration(tester).borderRadius, BorderRadius.zero);
    expect(_bandDecoration(tester).color, isNot(Colors.transparent));
    await gesture.up();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a selected row is a tile inside its box, whose corners stay', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchScreen(
        body: CatchPageBody.screen(
          child: CatchSection(children: [_row(selected: true)]),
        ),
      ),
    );
    final tile = find.descendant(
      of: find.byType(CatchRowPressSurface),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.key == null &&
            (widget.decoration as BoxDecoration?)?.color ==
                CatchTokens.of(
                  tester.element(find.byType(CatchIndexRow)),
                ).nested,
      ),
    );
    expect(tile, findsOneWidget);
    final box = tester.getRect(find.byType(CatchSectionSurface));
    expect(tester.getRect(tile), box.deflate(CatchSpacing.s1));
  });

  testWidgets('a row in a tile of its own is a rounded band', (tester) async {
    await _pump(
      tester,
      Padding(
        padding: const EdgeInsets.all(24),
        child: CatchSurface(child: CatchSection(children: [_row()])),
      ),
    );
    final row = tester.getRect(find.byKey(const ValueKey('row')));
    final gesture = await tester.startGesture(row.center);
    await tester.pump();

    final band = tester.getRect(_band);
    expect(band.left, row.left - CatchIndexRow.selectedBleed);
    expect(band.right, row.right + CatchIndexRow.selectedBleed);
    expect(
      _bandDecoration(tester).borderRadius,
      BorderRadius.circular(CatchRadius.md),
    );
    await gesture.up();
  });
}
