import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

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
  testWidgets('a new score ticks once; the same score does not', (
    tester,
  ) async {
    final ticks = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') ticks.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      _host(
        CatchRating.input(
          value: 2,
          onChanged: (_) {},
          optionLabelBuilder: (stars) => 'Rate $stars stars',
          optionKeyBuilder: (stars) => ValueKey('star-$stars'),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('star-2')));
    expect(ticks, isEmpty);

    await tester.tap(find.byKey(const ValueKey('star-4')));
    expect(ticks.single.arguments, 'HapticFeedbackType.selectionClick');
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

    final t = CatchTokens.of(tester.element(find.byType(CatchRating)));
    final stars = _stars(tester);
    expect(stars.every((star) => star.extent == CatchSpacing.s10), isTrue);
    expect(stars.map((star) => star.color), [
      t.ink,
      t.ink,
      t.line2,
      t.line2,
      t.line2,
    ]);
    expect(stars.map((star) => star.filled), [true, true, false, false, false]);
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
