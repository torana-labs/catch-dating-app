import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/catch_field/test_support.dart';

part 'control_interaction_tests.dart';

void main() {
  testWidgets('CatchStepper reports bounded changes', (tester) async {
    num value = 168;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => CatchStepper(
            value: value,
            min: 167,
            max: 169,
            step: 2,
            unit: 'cm',
            decreaseSemanticLabel: 'Decrease height',
            increaseSemanticLabel: 'Increase height',
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Increase height'));
    await tester.pump();
    expect(value, 169);
    expect(find.text('169 cm'), findsOneWidget);
    final decreaseVisual = tester.getRect(
      find.byKey(const ValueKey('catch-field-stepper-Decrease height-visual')),
    );
    final decreaseHit = tester.getRect(
      find.byKey(
        const ValueKey('catch-field-stepper-Decrease height-focus-outline'),
      ),
    );
    final stepperValue = tester.getRect(
      find.byKey(const ValueKey('catch-field-stepper-value')),
    );
    final increaseVisual = tester.getRect(
      find.byKey(const ValueKey('catch-field-stepper-Increase height-visual')),
    );
    final increaseHit = tester.getRect(
      find.byKey(
        const ValueKey('catch-field-stepper-Increase height-focus-outline'),
      ),
    );
    expect(
      stepperValue.left - decreaseVisual.right,
      closeTo(CatchFieldTokens.stepperGap, 0.1),
    );
    expect(
      increaseVisual.left - stepperValue.right,
      closeTo(CatchFieldTokens.stepperGap, 0.1),
    );
    // The circles end on the stepper's edges; their targets run inward.
    expect(decreaseVisual.centerLeft, decreaseHit.centerLeft);
    expect(increaseVisual.centerRight, increaseHit.centerRight);
    expectMinimumAccessibleTarget(
      tester,
      find.byKey(
        const ValueKey('catch-field-stepper-Decrease height-focus-outline'),
      ),
    );
    expectMinimumAccessibleTarget(
      tester,
      find.byKey(
        const ValueKey('catch-field-stepper-Increase height-focus-outline'),
      ),
    );

    final increase = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'Increase height',
      ),
    );
    expect(increase.properties.enabled, isFalse);
    expect(
      tester.widget<Icon>(find.byIcon(CatchIcons.add)).size,
      CatchFieldTokens.stepperGlyphExtent,
    );
  });

  testWidgets('CatchStepper hold cadence matches the handoff boundary', (
    tester,
  ) async {
    var steps = 0;
    await tester.pumpWidget(
      _wrap(
        CatchStepper(
          value: 168,
          min: 100,
          max: 220,
          decreaseSemanticLabel: 'Decrease height',
          increaseSemanticLabel: 'Increase height',
          onChanged: (_) => steps += 1,
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Increase height')),
    );
    await tester.pump();
    expect(steps, 1);

    await tester.pump(
      CatchFieldTokens.repeatDelay - const Duration(milliseconds: 1),
    );
    expect(steps, 1);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1));
    expect(steps, 2);

    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1000));
    expect(steps, 11);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 99));
    expect(steps, 11);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1));
    expect(steps, 12);
    await tester.pump(
      CatchFieldTokens.repeatAccelerated - const Duration(milliseconds: 1),
    );
    expect(steps, 12);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1));
    expect(steps, 13);
    await gesture.up();
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 1000));
    expect(steps, 13);
  });

  testWidgets('CatchStepper stops touch repeat after drag exit', (
    tester,
  ) async {
    var steps = 0;
    await tester.pumpWidget(
      _wrap(
        CatchStepper(
          value: 168,
          min: 100,
          max: 220,
          decreaseSemanticLabel: 'Decrease height',
          increaseSemanticLabel: 'Increase height',
          onChanged: (_) => steps += 1,
        ),
      ),
    );

    final target = find.bySemanticsLabel('Increase height');
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump();
    expect(steps, 1);

    await gesture.moveTo(
      tester.getRect(target).bottomRight + const Offset(8, 8),
    );
    await tester.pump(
      CatchFieldTokens.repeatDelay + const Duration(seconds: 1),
    );
    expect(steps, 1);
    await gesture.up();
  });

  _registerControlInteractionTests();

  for (final scale in [1.3, 2.0]) {
  }

}

bool _typing(WidgetTester tester, TextEditingController controller) => tester
    .widget<EditableText>(
      find.byWidgetPredicate(
        (widget) => widget is EditableText && widget.controller == controller,
      ),
    )
    .focusNode
    .hasFocus;

Widget _wrap(Widget child, {ThemeData? theme, double textScale = 1}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

Future<void> _pumpCatchFieldMotion(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(CatchMotion.base);
  await tester.pump();
}

void _noop() {}
