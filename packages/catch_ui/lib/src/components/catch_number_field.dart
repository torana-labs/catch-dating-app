import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A number a person types, with its unit in the box: "5.5 km".
///
/// It reports the number, or null while the box is empty. Only digits go in,
/// and a decimal point where [decimals] allows one. The bounds come from the
/// form (`CatchFormScope`), where [field] names it; the form says what is wrong
/// with a number outside them. A small whole number people step through is a
/// `CatchStepperField`, and money is a `CatchMoneyField`.
class CatchNumberField extends StatefulWidget {
  const CatchNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.field,
    this.help,
    this.error,
    this.optional = false,
    this.unit,
    this.decimals = 0,
  }) : prefix = null,
       assert(decimals >= 0);

  /// The box a `CatchMoneyField` draws, with the currency before the number.
  ///
  /// @internal Money has its own field; screens use that.
  const CatchNumberField.prefixed({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required String this.prefix,
    required this.decimals,
    this.field,
    this.help,
    this.error,
    this.optional = false,
  }) : unit = null;

  final String label;
  final num? value;

  /// Null locks the field.
  final ValueChanged<num?>? onChanged;
  final Object? field;
  final String? help;
  final String? error;
  final bool optional;

  /// What the number counts, after it: "km".
  final String? unit;
  final String? prefix;

  /// How many digits may follow the point.
  final int decimals;

  @override
  State<CatchNumberField> createState() => _CatchNumberFieldState();
}

class _CatchNumberFieldState extends State<CatchNumberField> {
  late final _controller = TextEditingController(text: _textOf(widget.value));

  @override
  void didUpdateWidget(CatchNumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Half-typed text such as "5." already reads as this number, so it stays.
    if (_numberIn(_controller.text) != widget.value) {
      _controller.text = _textOf(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _textOf(num? value) => switch (value) {
    null => '',
    final whole when whole == whole.roundToDouble() => '${whole.toInt()}',
    final part => part.toStringAsFixed(widget.decimals),
  };

  num? _numberIn(String text) => num.tryParse(text);

  @override
  Widget build(BuildContext context) {
    final decimals = widget.decimals;
    final onChanged = widget.onChanged;
    return CatchField.input(
      title: widget.label,
      titleMaxLines: 3,
      controller: _controller,
      contract: CatchFormScope.limitsOf(context, widget.field).constraints,
      onChanged: onChanged == null
          ? null
          : (text) {
              final number = _numberIn(text);
              if (number != widget.value) onChanged(number);
            },
      labelMode: CatchFormScope.labelModeOf(
        context,
        field: widget.field,
        optional: widget.optional,
        empty: widget.value == null,
        error: widget.error,
      ),
      helperText: widget.help,
      errorText: widget.error,
      prefixText: widget.prefix,
      suffixText: widget.unit,
      states: {if (onChanged == null) WidgetState.disabled},
      keyboardType: decimals == 0
          ? TextInputType.number
          : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [_NumberFormatter(decimals)],
    );
  }
}

/// Lets a number be typed digit by digit, and drops the commas and spaces of a
/// pasted one. Anything else leaves the box as it was.
class _NumberFormatter extends TextInputFormatter {
  _NumberFormatter(int decimals)
    : _shape = RegExp(
        decimals == 0 ? r'^\d*$' : '^\\d*(\\.\\d{0,$decimals})?\$',
      );

  final RegExp _shape;
  static final _grouping = RegExp(r'[,\s]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(_grouping, '');
    if (!_shape.hasMatch(text)) return oldValue;
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
