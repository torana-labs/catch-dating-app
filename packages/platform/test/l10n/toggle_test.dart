import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/catch_field/test_support.dart';

void main() {
  testWidgets(
    'CatchField choice toggle and stepper atoms activate from hardware keys',
    (tester) async {
      final previousHighlightStrategy = FocusManager.instance.highlightStrategy;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () =>
            FocusManager.instance.highlightStrategy = previousHighlightStrategy,
      );
      var selected = <String>{'English'};
      var height = 168;
      var visible = false;

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CatchChoiceInput<String>(
                    values: const ['English', 'Hindi'],
                    itemLabelBuilder: (value) => value,
                    selected: selected,
                    mode: CatchChipMode.multiple,
                    onChanged: (next) => setState(() => selected = next),
                  ),
                CatchStepper(
                  value: height,
                  min: 160,
                  max: 180,
                  decreaseSemanticLabel: 'Decrease height',
                  increaseSemanticLabel: 'Increase height',
                  onChanged: (next) => setState(() => height = next.toInt()),
                ),
                CatchSwitchRow(
                  title: 'Show my pace',
                  value: visible,
                  onChanged: (next) => setState(() => visible = next),
                ),
              ],
            ),
          ),
        ),
      );

      final chip = find.byKey(const ValueKey('catch-field-choice-Hindi'));
      Focus.of(tester.element(find.text('Hindi'))).requestFocus();
      await tester.pump();
      final chipDecoration =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: chip,
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .foregroundDecoration
              as BoxDecoration;
      expect(chipDecoration.border?.top.width, CatchFieldTokens.focusRingWidth);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selected, {'English', 'Hindi'});

      final stepperOutline = find.byKey(
        const ValueKey('catch-field-stepper-Increase height-focus-outline'),
      );
      Focus.of(tester.element(stepperOutline)).requestFocus();
      await tester.pump();
      final ring =
          tester.widget<DecoratedBox>(stepperOutline).decoration
              as ShapeDecoration;
      expect((ring.shape as OutlinedBorder).side.style, BorderStyle.solid);
      expect(
        tester.getSize(stepperOutline),
        Size.square(CatchStepperRepeatButton.hitExtent),
      );
      expect(
        tester.getSize(
          find.byKey(
            const ValueKey('catch-field-stepper-Increase height-visual'),
          ),
        ),
        const Size.square(CatchFieldTokens.stepperVisualExtent),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(height, 169);

      final toggle = find.byType(CatchToggleInput);
      Focus.of(
        tester.element(
          find.descendant(of: toggle, matching: find.byType(CustomPaint)).last,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(visible, isTrue);
    },
  );

  for (final scale in [1.3, 2.0]) {
  }

}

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
