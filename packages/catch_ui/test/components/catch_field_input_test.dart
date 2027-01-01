import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a field keeps to its limit and says what is wrong', (
    tester,
  ) async {
    final changes = <String>[];
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: Form(
            key: form,
            child: CatchField.input(
              copy: _copy,
              title: 'Code',
              controller: controller,
              maxLength: 3,
              onValidate: _validate,
              onChanged: changes.add,
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'A');
    expect(changes, ['A']);
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Use at least two letters.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ABCD');
    expect(controller.text, 'ABC');
    expect(changes.last, 'ABC');
    expect(form.currentState!.validate(), isTrue);
    await tester.pump();
    expect(find.text('Use at least two letters.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final size in CatchFieldSize.values) {
    testWidgets('a prefix and a suffix sit on the typed text in ${size.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: CatchField.input(
              copy: _copy,
              title: 'Handle',
              size: size,
              initialValue: 'lanternlane',
              prefixText: '@',
              suffixText: 'km',
            ),
          ),
        ),
      );
      final typed = tester.renderObject<RenderEditable>(
        find.byElementPredicate(
          (element) => element.renderObject is RenderEditable,
        ),
      );
      double baseline(RenderBox box) =>
          box.localToGlobal(Offset.zero).dy +
          box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
      for (final affix in ['@', 'km']) {
        final text = tester.renderObject<RenderParagraph>(find.text(affix));
        expect(baseline(text), closeTo(baseline(typed), 0.5), reason: affix);
        expect(
          text.text.style!.fontSize,
          typed.text!.style!.fontSize,
          reason: affix,
        );
        expect(
          text.text.style!.height,
          typed.text!.style!.height,
          reason: affix,
        );
      }
    });
  }
}

String? _validate(String? value) =>
    (value?.length ?? 0) < 2 ? 'Use at least two letters.' : null;
String _label(String value) => value;
String _nullableLabel(String? value) => value ?? '';
String _length(String label, int length) => '$label $length';
const _copy = CatchFieldCopy(
  label: CatchFieldLabelTextCopy(
    optionalLabel: 'Optional',
    optionalSuffix: ' Optional',
    optionalSemantics: _label,
  ),
  validation: CatchFormValidationCopy(
    requiredMessage: _label,
    minLengthMessage: _length,
    maxLengthMessage: _length,
    patternMessage: _label,
  ),
  cancelLabel: 'Cancel',
  doneLabel: 'Done',
  savingLabel: 'Saving',
  savingSemanticLabel: 'Saving',
  savedSemanticLabel: 'Saved',
  emptyValueText: _label,
  clearTooltip: _nullableLabel,
);
