import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _boxKey = ValueKey<String>('catch-field-input-box');
const _rowKey = ValueKey<String>('price-and-places');
const _priceKey = ValueKey<String>('price');

/// A price field beside a places stepper field, as the ticket step lays them.
Widget _row({
  required int value,
  required ValueChanged<int>? onChanged,
  int min = 1,
  int max = 500,
  double width = 390,
}) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(CatchSpacing.s5),
          child: Row(
            key: _rowKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: CatchField.input(
                  key: _priceKey,
                  copy: _copy,
                  title: 'Price',
                  contractExemption: 'A test field.',
                  initialValue: '499',
                ),
              ),
              const SizedBox(width: CatchSpacing.s4),
              CatchStepperField(
                copy: _copy,
                title: 'Places',
                contractExemption: 'A test field.',
                value: value,
                min: min,
                max: max,
                decreaseSemanticLabel: 'Fewer places',
                increaseSemanticLabel: 'More places',
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// The row with the value held in state, as a screen holds it.
class _Held extends StatefulWidget {
  const _Held({required this.start, required this.changes});

  final int start;
  final List<int> changes;
  @override
  State<_Held> createState() => _HeldState();
}

class _HeldState extends State<_Held> {
  late int _value = widget.start;

  @override
  Widget build(BuildContext context) => _row(
    value: _value,
    onChanged: (value) {
      widget.changes.add(value);
      setState(() => _value = value);
    },
  );
}

Finder get _places => find.descendant(
  of: find.byType(CatchStepperField),
  matching: find.byType(EditableText),
);

void main() {
  testWidgets('a number the record may leave out never reads as optional', (
    tester,
  ) async {
    int? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchStepperField(
            copy: _copy,
            title: 'Rounds',
            value: 4,
            contract: const CatchContractFieldConstraints(
              path: 'rounds',
              minimum: 1,
              maximum: 4,
            ),
            decreaseSemanticLabel: 'Fewer rounds',
            increaseSemanticLabel: 'More rounds',
            onChanged: (value) => changed = value,
          ),
        ),
      ),
    );

    expect(find.textContaining('Optional'), findsNothing);
    await tester.tap(find.bySemanticsLabel('More rounds'));
    expect(changed, isNull, reason: 'the record allows no more than four');
    await tester.tap(find.bySemanticsLabel('Fewer rounds'));
    expect(changed, 3);
  });

  testWidgets('its box stands as tall as the text field beside it, with a '
      'chip at each end', (tester) async {
    await tester.pumpWidget(_row(value: 30, onChanged: (_) {}));

    final price = tester.getRect(
      find.descendant(of: find.byKey(_priceKey), matching: find.byKey(_boxKey)),
    );
    final places = tester.getRect(
      find.descendant(
        of: find.byType(CatchStepperField),
        matching: find.byKey(_boxKey),
      ),
    );
    expect(places.top, price.top);
    expect(places.height, price.height);
    expect(places.height, CatchFieldTokens.boxMinHeight);

    final minus = tester.getRect(
      find.byKey(const ValueKey('catch-field-stepper-Fewer places-visual')),
    );
    final plus = tester.getRect(
      find.byKey(const ValueKey('catch-field-stepper-More places-visual')),
    );
    // Each chip sits as far from the box's side as from its top and bottom.
    expect(minus.size, const Size.square(CatchFieldTokens.stepperChipExtent));
    expect(minus.top - places.top, CatchFieldTokens.stepperChipEdgeInset);
    expect(
      minus.left - places.left,
      closeTo(CatchFieldTokens.stepperChipEdgeInset, 2),
    );
    expect(
      places.right - plus.right,
      closeTo(CatchFieldTokens.stepperChipEdgeInset, 2),
    );
    // The number sits centered between them.
    final number = tester.getRect(find.text('30'));
    expect(number.center.dx, closeTo(places.center.dx, 1));
    expect(number.left, greaterThan(minus.right));
    expect(number.right, lessThan(plus.left));
  });

  testWidgets('fits beside a price on a 320 px phone at its longest number', (
    tester,
  ) async {
    await tester.pumpWidget(_row(value: 500, onChanged: (_) {}, width: 320));
    expect(tester.takeException(), isNull);
    final row = tester.getRect(find.byKey(_rowKey));
    final places = tester.getRect(find.byType(CatchStepperField));
    expect(places.right, lessThanOrEqualTo(row.right));
    // The price keeps room for its label on one line.
    expect(tester.getSize(find.text('Price')).height, lessThan(24));
  });

  testWidgets('a chip steps the number and stops at the limits', (
    tester,
  ) async {
    final changes = <int>[];
    await tester.pumpWidget(_Held(start: 2, changes: changes));

    await tester.tap(find.bySemanticsLabel('Fewer places'));
    await tester.pump();
    expect(changes, [1]);
    expect(find.text('1'), findsOneWidget);

    // At the lowest value the minus chip no longer steps.
    await tester.tap(find.bySemanticsLabel('Fewer places'));
    await tester.pump();
    expect(changes, [1]);

    await tester.tap(find.bySemanticsLabel('More places'));
    await tester.pump();
    expect(changes, [1, 2]);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a typed number inside the limits is reported as typed', (
    tester,
  ) async {
    final changes = <int>[];
    await tester.pumpWidget(_Held(start: 30, changes: changes));

    await tester.enterText(_places, '120');
    await tester.pump();
    expect(changes.last, 120);
    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('leaving the field brings a number past a limit back to it, '
      'and an empty field back to the last number', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(_Held(start: 30, changes: changes));

    // Four digits cannot be typed against a three digit limit, and 999 is
    // past it.
    await tester.enterText(_places, '999');
    await tester.pump();
    expect(changes, isEmpty);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(changes, [500]);
    expect(find.text('500'), findsOneWidget);

    await tester.enterText(_places, '');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(changes, [500]);
    expect(find.text('500'), findsOneWidget);
  });

  testWidgets('without a change callback it is disabled', (tester) async {
    await tester.pumpWidget(_row(value: 30, onChanged: null));
    for (final label in ['Fewer places', 'More places']) {
      final chip = tester.widget<CatchStepperRepeatButton>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CatchStepperRepeatButton &&
              widget.semanticLabel == label,
        ),
      );
      expect(chip.enabled, isFalse, reason: label);
    }
    expect(find.text('30'), findsOneWidget);
    expect(tester.widget<EditableText>(_places).readOnly, isTrue);
  });
}

String _label(String value) => value;
String _nullableLabel(String? value) => value == null ? '' : 'Clear $value';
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
