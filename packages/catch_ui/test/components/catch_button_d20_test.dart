import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

// Blueprint D20: one shape, three heights, an unfilled outline and one state
// model for every labelled action.
void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget button, {
    bool disableAnimations = false,
    ThemeData? theme,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: theme ?? CatchTheme.light,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: Center(child: button),
          ),
        ),
      ),
    );
  }

  // The button's face: its fill, corners and outline.
  final face = find.byKey(const ValueKey('catch_button.face'));

  BoxDecoration buttonDecoration(WidgetTester tester) =>
      tester.widget<DecoratedBox>(face).decoration as BoxDecoration;

  Size buttonSize(WidgetTester tester) => tester.getSize(face);

  for (final mode in CatchButtonMode.values) {
    testWidgets('$mode draws 10 px corners', (tester) async {
      await pump(
        tester,
        CatchButton(label: 'Continue', onPressed: () {}, mode: mode),
      );
      expect(
        buttonDecoration(tester).borderRadius,
        BorderRadius.circular(CatchButtonTokens.radius),
      );
    });
  }

  testWidgets('sizes draw the D20 heights', (tester) async {
    const expected = {
      CatchButtonSize.sm: CatchButtonTokens.smallHeight,
      CatchButtonSize.md: CatchButtonTokens.mediumHeight,
      CatchButtonSize.lg: CatchButtonTokens.largeHeight,
    };
    for (final entry in expected.entries) {
      await pump(
        tester,
        CatchButton(label: 'Continue', onPressed: () {}, size: entry.key),
      );
      expect(buttonSize(tester).height, entry.value, reason: '${entry.key}');
    }
  });

  testWidgets('a two-line small label grows the face; the tap area stays 44', (
    tester,
  ) async {
    // A label wraps only at large text sizes.
    await pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: SizedBox(
          width: 120,
          child: CatchButton(
            label: 'Send the reminder to every guest',
            onPressed: () {},
            size: CatchButtonSize.sm,
            fullWidth: true,
          ),
        ),
      ),
    );
    expect(
      buttonSize(tester).height,
      greaterThan(CatchButtonTokens.smallHeight),
    );
    expect(
      tester.getSize(find.byType(CatchButton)).height,
      greaterThanOrEqualTo(CatchPlatformTokens.minimumInteractiveExtent),
    );

    await pump(
      tester,
      CatchButton(label: 'Edit', onPressed: () {}, size: CatchButtonSize.sm),
    );
    expect(buttonSize(tester).height, CatchButtonTokens.smallHeight);
    expect(
      tester.getSize(find.byType(CatchButton)).height,
      greaterThanOrEqualTo(CatchPlatformTokens.minimumInteractiveExtent),
    );
  });

  testWidgets('secondary has no fill and the shared control outline', (
    tester,
  ) async {
    await pump(
      tester,
      CatchButton(
        label: 'Save draft',
        onPressed: () {},
        variant: CatchButtonVariant.secondary,
      ),
    );
    final decoration = buttonDecoration(tester);
    final tokens = CatchTokens.of(tester.element(find.byType(CatchButton)));
    expect(decoration.color, Colors.transparent);
    expect(
      (decoration.border! as Border).top.color,
      CatchBorder.resolve(tokens, CatchBorderRole.control).color,
    );
  });

  testWidgets('danger labels stay legible in both themes', (tester) async {
    Color? labelColor() => tester
        .widget<RichText>(
          find.descendant(
            of: find.byType(CatchButton),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style
        ?.color;
    final expected = {
      CatchTheme.light: CatchTokens.editorialWhite,
      CatchTheme.dark: CatchTokens.dark.primaryInk,
    };
    for (final entry in expected.entries) {
      await pump(
        tester,
        CatchButton(
          label: 'Delete',
          onPressed: () {},
          variant: CatchButtonVariant.danger,
        ),
        theme: entry.key,
      );
      // MaterialApp animates a theme change; read the settled label.
      await pumpUi(tester);
      expect(labelColor(), entry.value);
    }
  });

  testWidgets('keyboard focus draws a ring outside without resizing', (
    tester,
  ) async {
    await pump(tester, CatchButton(label: 'Continue', onPressed: () {}));
    final restingSize = buttonSize(tester);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await pumpUi(tester);
    expect(buttonSize(tester), restingSize);
    final ring = find.byKey(const ValueKey('catch_button.focus_ring'));
    expect(ring, findsOneWidget);
    final decoration =
        tester.widget<DecoratedBox>(ring).decoration as BoxDecoration;
    expect(
      (decoration.border! as Border).top.width,
      CatchButtonTokens.focusRingWidth,
    );
    final buttonRect = tester.getRect(face);
    expect(
      tester.getRect(ring),
      buttonRect.inflate(
        CatchButtonTokens.focusRingOffset + CatchButtonTokens.focusRingWidth,
      ),
    );
  });

  testWidgets('press does not scale under reduced motion', (tester) async {
    await pump(
      tester,
      CatchButton(label: 'Continue', onPressed: () {}),
      disableAnimations: true,
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CatchButton)),
    );
    await tester.pump();
    final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(scale.scale, 1);
    await gesture.up();
  });
}
