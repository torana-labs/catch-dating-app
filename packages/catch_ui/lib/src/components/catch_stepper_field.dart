import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/components/catch_field_copy.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_field_label_text_mode.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/components/catch_stepper_repeat_button.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A whole number in a field's box that the reader steps or types.
///
/// The box is a text field's: the same height, outline and corner, so it sits
/// level beside one. A grey minus chip holds its leading end and a grey plus
/// chip its trailing end, each the look of the dial-code chip in a phone
/// field, and the number sits centered between them. Tapping the number opens
/// the number keyboard. Holding a chip keeps stepping.
///
/// [onChanged] receives every value inside the bounds as it is stepped or
/// typed. A typed number outside them is brought to the nearer limit when the
/// reader leaves the field, and an empty field returns to [value].
///
/// In a row the field keeps the width its chips and its longest number need,
/// at any text size, so the field beside it takes the rest. Under a parent
/// that sets its width, such as a stretched column, it fills that width.
///
/// Use `CatchStepper` at the end of a setting row, where no field sits beside
/// the number.
class CatchStepperField extends StatefulWidget with CatchOutlinedField {
  const CatchStepperField({
    super.key,
    this.copy,
    required this.title,
    required this.value,
    required this.onChanged,
    this.field,
    this.help,
    this.min,
    this.max,
    this.decreaseSemanticLabel,
    this.increaseSemanticLabel,
    this.contract,
    this.contractExemption,
    this.inputKey,
  }) : assert(
         min == null || max == null || min <= max,
         'CatchStepperField needs min at or under max.',
       );

  /// Words for this field alone; null says what the app's scope says.
  final CatchFieldCopy? copy;
  final String title;
  final int value;

  /// Null draws the field disabled.
  final ValueChanged<int>? onChanged;

  /// What the form calls this field; its bounds come from there
  /// (`CatchFormScope`), unless [min] and [max] say otherwise.
  final Object? field;
  final String? help;
  final int? min;
  final int? max;

  /// What a screen reader says for the two chips; null says "Fewer places" and
  /// "More places" from the [title].
  final String? decreaseSemanticLabel;
  final String? increaseSemanticLabel;
  final CatchContractFieldConstraints? contract;
  final String? contractExemption;

  /// The key of the text entry, for tests that type into it.
  final Key? inputKey;

  @override
  State<CatchStepperField> createState() => _CatchStepperFieldState();
}

class _CatchStepperFieldState extends State<CatchStepperField> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.value}',
  );
  final FocusNode _focusNode = FocusNode(debugLabel: 'CatchStepperField');
  late int _min;
  late int _max;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readBounds();
  }

  void _readBounds() {
    final limits = CatchFormScope.limitsOf(context, widget.field);
    final min = widget.min ?? limits.min?.toInt();
    final max = widget.max ?? limits.max?.toInt();
    assert(min != null && max != null, 'CatchStepperField needs its bounds.');
    _min = min ?? 0;
    _max = max ?? widget.value;
  }

  @override
  void didUpdateWidget(CatchStepperField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _readBounds();
    // A step, or a value the owner set, replaces what the box shows. Text the
    // reader is typing already reads as this value and keeps its cursor.
    if (int.tryParse(_controller.text) != widget.value) _show(widget.value);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _show(int value) {
    final text = '$value';
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _typed(String text) {
    final typed = int.tryParse(text);
    if (typed == null || typed < _min || typed > _max) return;
    if (typed != widget.value) widget.onChanged?.call(typed);
  }

  /// Leaving the field settles what was typed: a number past a limit becomes
  /// that limit, and no number becomes the last value.
  void _settle() {
    final typed = int.tryParse(_controller.text);
    final settled = typed == null ? widget.value : typed.clamp(_min, _max);
    _show(settled);
    if (settled != widget.value) widget.onChanged?.call(settled);
  }

  void _step(int delta) {
    final next = (widget.value + delta).clamp(_min, _max);
    if (next == widget.value) return;
    catchSelectionHaptic();
    _show(next);
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final words = CatchCopyScope.of(context);
    // The box pads its slots as it pads text. A chip sits nearer the edge,
    // as far from it as from the box's top and bottom.
    const pull =
        CatchFieldTokens.boxHorizontalPadding -
        CatchFieldTokens.stepperChipEdgeInset;
    // Room for the longest number the limits allow, at the reader's text
    // size, so a step never changes the field's width.
    final digits = TextPainter(
      text: TextSpan(
        text: '0' * '$_max'.length,
        style: CatchTextStyles.fieldRowValue(
          context,
          color: CatchTokens.of(context).ink,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width =
        2 *
            (CatchFieldTokens.boxHorizontalPadding +
                CatchFieldTokens.boxBorderWidth +
                CatchFieldTokens.stepperChipExtent +
                CatchFieldTokens.boxSlotGap) +
        digits.width +
        CatchFieldTokens.stepperValueSlack;
    digits.dispose();
    return SizedBox(
      width: width,
      child: CatchField.input(
        key: widget.inputKey,
        copy: widget.copy,
        title: widget.title,
        helperText: widget.help,
        // It always holds a number, so there is nothing to leave out.
        labelMode: CatchFieldLabelTextMode.visible,
        contract: widget.contract,
        contractExemption: widget.contractExemption,
        controller: _controller,
        focusNode: _focusNode,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        textAlign: TextAlign.center,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter('$_max'.length),
        ],
        states: {if (!enabled) WidgetState.disabled},
        onChanged: _typed,
        onFocusChanged: (focused) {
          if (!focused) _settle();
        },
        leading: Transform.translate(
          offset: Offset(
            Directionality.of(context) == TextDirection.rtl ? pull : -pull,
            0,
          ),
          child: CatchStepperRepeatButton.chip(
            icon: CatchIcons.remove,
            semanticLabel:
                widget.decreaseSemanticLabel ?? words.fewer(widget.title),
            enabled: enabled && widget.value > _min,
            onStep: () => _step(-1),
          ),
        ),
        trailing: Transform.translate(
          offset: Offset(
            Directionality.of(context) == TextDirection.rtl ? -pull : pull,
            0,
          ),
          child: CatchStepperRepeatButton.chip(
            icon: CatchIcons.add,
            semanticLabel:
                widget.increaseSemanticLabel ?? words.more(widget.title),
            enabled: enabled && widget.value < _max,
            onStep: () => _step(1),
          ),
        ),
      ),
    );
  }
}
