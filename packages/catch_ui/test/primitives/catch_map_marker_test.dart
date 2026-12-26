import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _format = CatchFormat.games;

Widget _host(Widget child, {CatchThemeMode theme = CatchThemeMode.day}) =>
    MaterialApp(
      home: CatchRoot(
        theme: theme,
        child: Center(child: child),
      ),
    );

/// The dot, then the label's pill when there is one.
List<BoxDecoration> _decorations(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(CatchMapMarker),
      matching: find.byType(DecoratedBox),
    ),
  ))
    box.decoration as BoxDecoration,
];

Color? _labelColor(WidgetTester tester, String label) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: find.text(label), matching: find.byType(RichText)),
    )
    .text
    .style
    ?.color;

void main() {
  testWidgets('an unlabelled marker is a dot in its format colour', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const CatchMapMarker(format: _format)));

    final dot = _decorations(tester).single;
    expect(dot.color, _format.accent);
    expect(dot.shape, BoxShape.circle);
    expect(dot.border?.top.color, CatchTokens.light.ground);
    expect(dot.boxShadow, CatchElevation.mapPin);
    expect(
      tester.getSize(find.byType(CatchMapMarker)),
      Size.square(CatchMapMarker.dotExtent(selected: false)),
    );
  });

  testWidgets('a resting marker keeps its label, on the ground', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const CatchMapMarker(format: _format, label: ' Trivia · Tue ')),
    );

    expect(find.text('Trivia · Tue'), findsOneWidget);
    final [_, pill] = _decorations(tester);
    expect(pill.color, CatchTokens.light.ground);
    expect(_labelColor(tester, 'Trivia · Tue'), CatchTokens.light.ink);
  });

  testWidgets('a selected marker grows and fills its label with the format', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const CatchMapMarker(
          format: _format,
          selected: true,
          label: 'Trivia · Tue',
        ),
      ),
    );

    final [_, pill] = _decorations(tester);
    expect(pill.color, _format.accent);
    expect(_labelColor(tester, 'Trivia · Tue'), _format.ink);
    expect(
      CatchMapMarker.dotExtent(selected: true),
      greaterThan(CatchMapMarker.dotExtent(selected: false)),
    );
  });

  testWidgets('a blank label draws no pill', (tester) async {
    await tester.pumpWidget(
      _host(const CatchMapMarker(format: _format, selected: true, label: '  ')),
    );

    expect(_decorations(tester), hasLength(1));
  });

  testWidgets('a long label stops at the widest pill', (tester) async {
    const label = 'The amphitheatre steps beside the old harbour gate';
    await tester.pumpWidget(
      _host(const CatchMapMarker(format: _format, label: label)),
    );

    expect(
      tester.getSize(find.byType(CatchMapMarker)).width,
      CatchMapMarker.dotExtent(selected: false) +
          CatchMapMarker.labelGap +
          CatchMapMarker.labelMaxWidth,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wider limit lets a long label run past the usual one', (
    tester,
  ) async {
    const limit = CatchMapMarker.labelMaxWidth * 2;
    await tester.pumpWidget(
      _host(
        const CatchMapMarker(
          format: _format,
          label: 'The amphitheatre steps beside the old harbour gate',
          maxLabelWidth: limit,
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(CatchMapMarker)).width,
      CatchMapMarker.dotExtent(selected: false) +
          CatchMapMarker.labelGap +
          limit,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the night label takes the night ground and ink', (tester) async {
    await tester.pumpWidget(
      _host(
        const CatchMapMarker(format: _format, label: 'Trivia · Tue'),
        theme: CatchThemeMode.night,
      ),
    );

    final [_, pill] = _decorations(tester);
    expect(pill.color, CatchTokens.dark.ground);
    expect(_labelColor(tester, 'Trivia · Tue'), CatchTokens.dark.ink);
  });

  testWidgets('a tappable marker takes taps on its dot and its label', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        CatchMapMarker(
          format: _format,
          label: 'Trivia · Tue',
          onTap: () => taps++,
        ),
      ),
    );

    final marker = tester.getRect(find.byType(CatchMapMarker));
    await tester.tapAt(
      marker.centerLeft + Offset(CatchMapMarker.anchorX(selected: false), 0),
    );
    expect(taps, 1);
    await tester.tapAt(tester.getCenter(find.text('Trivia · Tue')));
    expect(taps, 2);
  });

  testWidgets('a bare dot still has a full tap target around its anchor', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(CatchMapMarker(format: _format, onTap: () {})),
    );

    final marker = tester.getRect(find.byType(CatchMapMarker));
    expect(
      marker.size,
      Size.square(CatchPlatformTokens.minimumInteractiveExtent),
    );
    final dot = tester.getRect(
      find.descendant(
        of: find.byType(CatchMapMarker),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      dot.center - marker.centerLeft,
      Offset(CatchMapMarker.anchorX(selected: false), 0),
    );
  });

  testWidgets('an inert marker adds no gesture handling', (tester) async {
    await tester.pumpWidget(_host(const CatchMapMarker(format: _format)));

    expect(
      find.descendant(
        of: find.byType(CatchMapMarker),
        matching: find.byType(GestureDetector),
      ),
      findsNothing,
    );
  });
}
