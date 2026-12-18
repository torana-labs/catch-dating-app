import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_rating.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {CatchThemeMode theme = CatchThemeMode.day}) =>
    MaterialApp(
      home: CatchRoot(
        theme: theme,
        child: Center(child: child),
      ),
    );

List<Icon> _stars(WidgetTester tester) =>
    tester.widgetList<Icon>(find.byType(Icon)).toList();

void main() {
  testWidgets('a score fills its stars in ink and leaves the rest empty', (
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
    expect(stars.every((star) => star.size == CatchIconSize.rating), isTrue);
  });

  testWidgets('a score is clamped to five stars and sized by its size', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const CatchRating(value: 9, size: CatchRatingSize.md)),
    );

    final t = CatchTokens.of(tester.element(find.byType(CatchRating)));
    final stars = _stars(tester);
    expect(stars.every((star) => star.color == t.ink), isTrue);
    expect(stars.every((star) => star.size == CatchIconSize.xs), isTrue);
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
            CatchRating(value: 2),
          ],
        ),
      ),
    );

    expect(find.bySemanticsLabel('4 out of 5'), findsOneWidget);
    final silent = tester.getSemantics(find.byType(CatchRating).last);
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
          optionLabel: (stars) => 'Rate $stars stars',
          optionKey: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('star-4')));
    expect(chosen, [4]);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Rate 2 stars')),
      containsSemantics(isButton: true, isSelected: true, isEnabled: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Rate 5 stars')),
      containsSemantics(isButton: true, isSelected: false),
    );

    final stars = _stars(tester);
    expect(stars.every((star) => star.size == CatchSpacing.s10), isTrue);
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
          optionLabel: (stars) => 'Rate $stars stars',
          optionKey: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('star-5')));
    expect(chosen, isEmpty);
    final t = CatchTokens.of(tester.element(find.byType(CatchRating)));
    expect(_stars(tester).where((star) => star.color == t.ink), hasLength(3));
  });

  testWidgets('a hint shows over a choice on long press', (tester) async {
    await tester.pumpWidget(
      _host(
        CatchRating.input(
          value: 0,
          onChanged: (_) {},
          optionLabel: (stars) => 'Rate $stars stars',
          optionHint: (stars) => '$stars stars',
          optionKey: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    expect(find.byType(CatchTooltip), findsNWidgets(CatchRating.starCount));
    await tester.longPress(find.byKey(const ValueKey('star-3')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3 stars'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
