import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _accent = Color(0xFF2E7D5B);

Widget _host(Widget child) => MaterialApp(
  home: CatchRoot(
    theme: CatchThemeMode.day,
    child: Center(child: child),
  ),
);

Icon _glyph(WidgetTester tester) => tester.widget<Icon>(
  find.descendant(
    of: find.byType(CatchMapMarker),
    matching: find.byIcon(CatchIcons.location),
  ),
);

void main() {
  testWidgets('a resting marker draws the glyph in its accent', (tester) async {
    await tester.pumpWidget(_host(const CatchMapMarker(accent: _accent)));

    final glyph = _glyph(tester);
    expect(glyph.color, _accent);
    expect(glyph.size, CatchLayout.activityMapPinRestingSize);
    expect(glyph.shadows, hasLength(1));
    expect(find.byType(CatchBadge), findsNothing);
  });

  testWidgets('a selected marker grows and flags its label in capitals', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const CatchMapMarker(
          accent: _accent,
          selected: true,
          label: ' Dinner ',
        ),
      ),
    );

    expect(_glyph(tester).size, CatchLayout.activityMapPinSelectedSize);
    expect(find.byType(CatchBadge), findsOneWidget);
    expect(find.text('DINNER'), findsOneWidget);
  });

  testWidgets('a label shows only on a selected marker and never blank', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CatchMapMarker(accent: _accent, label: 'Dinner'),
            CatchMapMarker(accent: _accent, selected: true, label: '  '),
          ],
        ),
      ),
    );

    expect(find.byType(CatchBadge), findsNothing);
  });

  testWidgets('a size overrides the glyph size in either state', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const CatchMapMarker(accent: _accent, selected: true, size: 44)),
    );

    expect(_glyph(tester).size, 44);
  });

  testWidgets('a tappable marker takes taps on its glyph, not between', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        CatchMapMarker(
          accent: _accent,
          selected: true,
          label: 'Dinner',
          onTap: () => taps++,
        ),
      ),
    );

    await tester.tap(find.byIcon(CatchIcons.location));
    expect(taps, 1);

    final flag = tester.getRect(find.byType(CatchBadge));
    final glyph = tester.getRect(find.byIcon(CatchIcons.location));
    await tester.tapAt(Offset(glyph.center.dx, (flag.bottom + glyph.top) / 2));
    expect(taps, 1);
  });

  testWidgets('an inert marker adds no gesture handling', (tester) async {
    await tester.pumpWidget(_host(const CatchMapMarker(accent: _accent)));

    expect(
      find.descendant(
        of: find.byType(CatchMapMarker),
        matching: find.byType(GestureDetector),
      ),
      findsNothing,
    );
  });
}
