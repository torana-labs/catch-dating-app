import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_helpers.dart';

Widget _host(Widget child, {CatchThemeMode theme = CatchThemeMode.day}) =>
    MaterialApp(
      home: CatchRoot(
        theme: theme,
        child: Center(child: child),
      ),
    );

/// One drawn star: its color, whether it is filled, and its square extent.
typedef _Star = ({Color color, bool filled, double extent});

List<_Star> _stars(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(
    find.descendant(
      of: find.byType(CatchRating),
      matching: find.byType(CustomPaint),
    ),
  ))
    if (paint.painter case final dynamic star?)
      (
        color: star.color as Color,
        filled: star.filled as bool,
        extent: paint.size.width,
      ),
];

void main() {
  testWidgets('a score fills its stars in ink and outlines the rest', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const CatchRating(value: 3)));

    final t = CatchTokens.of(tester.element(find.byType(CatchRating)));
    final stars = _stars(tester);
    expect(stars, hasLength(CatchRating.starCount));
    expect(stars.map((star) => star.color), [
      t.ink,
      t.ink,
      t.ink,
      t.line2,
      t.line2,
    ]);
    expect(stars.map((star) => star.filled), [true, true, true, false, false]);
    expect(stars.every((star) => star.extent == CatchIconSize.rating), isTrue);
  });

  testWidgets('a score is clamped to five stars and sized by its size', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const CatchRating(value: 9, size: CatchRatingSize.md)),
    );

    final t = CatchTokens.of(tester.element(find.byType(CatchRating)));
    final stars = _stars(tester);
    expect(stars.every((star) => star.color == t.ink && star.filled), isTrue);
    expect(stars.every((star) => star.extent == CatchIconSize.xs), isTrue);
  });

  testWidgets('a labelled score reads as one image; an unlabelled one is '
      'silent', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CatchRating(value: 4, label: '4 out of 5'),
            CatchRating(key: ValueKey('silent'), value: 2),
          ],
        ),
      ),
    );

    expect(find.bySemanticsLabel('4 out of 5'), findsOneWidget);
    final silent = tester.getSemantics(find.byKey(const ValueKey('silent')));
    expect(silent.label, isEmpty);
    handle.dispose();
  });

  testWidgets('an input reports the tapped star and names each choice', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final chosen = <int>[];
    await tester.pumpWidget(
      _host(
        CatchRating.input(
          value: 2,
          onChanged: chosen.add,
          optionLabelBuilder: (stars) => 'Rate $stars stars',
          optionKeyBuilder: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('star-4')));
    expect(chosen, [4]);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Rate 2 stars')),
      isSemantics(isButton: true, isSelected: true, isEnabled: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Rate 5 stars')),
      isSemantics(isButton: true, isSelected: false),
    );

    final stars = _stars(tester);
    expect(stars.every((star) => star.extent == CatchSpacing.s10), isTrue);
    expect(stars.where((star) => star.filled), hasLength(2));
    handle.dispose();
  });

  testWidgets('a disabled input keeps its stars and ignores taps', (
    tester,
  ) async {
    final chosen = <int>[];
    await tester.pumpWidget(
      _host(
        CatchRating.input(
          value: 3,
          enabled: false,
          onChanged: chosen.add,
          optionLabelBuilder: (stars) => 'Rate $stars stars',
          optionKeyBuilder: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('star-5')));
    expect(chosen, isEmpty);
    final t = CatchTokens.of(tester.element(find.byType(CatchRating)));
    expect(
      _stars(tester).where((star) => star.color == t.ink && star.filled),
      hasLength(3),
    );
  });

  testWidgets('a hint shows over a choice on long press', (tester) async {
    await tester.pumpWidget(
      _host(
        CatchRating.input(
          value: 0,
          onChanged: (_) {},
          optionLabelBuilder: (stars) => 'Rate $stars stars',
          optionHintBuilder: (stars) => '$stars stars',
          optionKeyBuilder: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    expect(find.byType(CatchTooltip), findsNWidgets(CatchRating.starCount));
    await tester.longPress(find.byKey(const ValueKey('star-3')));
    await pumpUiFor(tester, const Duration(milliseconds: 300));
    expect(find.text('3 stars'), findsOneWidget);
    await pumpUiFor(tester, const Duration(seconds: 2));
  });
}
