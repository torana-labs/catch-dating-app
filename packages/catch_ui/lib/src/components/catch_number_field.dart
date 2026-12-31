import 'package:catch_ui/src/components/catch_currency.dart';
import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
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
class CatchNumberField extends StatefulWidget with CatchOutlinedField {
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
  }) : currency = null,
       assert(decimals >= 0);

  /// The box a `CatchMoneyField` draws: the currency before the number, and
  /// the number's digits in groups.
  ///
  /// @internal Money has its own field; screens use that.
  const CatchNumberField.money({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required CatchCurrency this.currency,
    this.field,
    this.help,
    this.error,
    this.optional = false,
  }) : unit = null,
       decimals = 0;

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
  final CatchCurrency? currency;

  /// How many digits may follow the point. Money has as many as its currency.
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
    if (_numberIn(_controller.text) != widget.value ||
        oldWidget.currency != widget.currency) {
      _controller.text = _textOf(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _decimals => widget.currency?.decimals ?? widget.decimals;

  String _textOf(num? value) => switch (value) {
    null => '',
    final whole when whole == whole.roundToDouble() => _grouped(
      '${whole.toInt()}',
      widget.currency,
    ),
    final part => _grouped(part.toStringAsFixed(_decimals), widget.currency),
  };

  num? _numberIn(String text) => num.tryParse(text.replaceAll(',', ''));

  @override
  Widget build(BuildContext context) {
    final decimals = _decimals;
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
      prefixText: widget.currency?.symbol,
      suffixText: widget.unit,
      states: {if (onChanged == null) WidgetState.disabled},
      keyboardType: decimals == 0
          ? TextInputType.number
          : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [_NumberFormatter(decimals, widget.currency)],
    );
  }
}

/// The digits before the point of [plain], in [currency]'s groups. A number
/// that isn't money stays as it is.
String _grouped(String plain, CatchCurrency? currency) {
  if (currency == null) return plain;
  final point = plain.indexOf('.');
  final whole = point < 0 ? plain : plain.substring(0, point);
  if (whole.length <= 3) return plain;
  final groups = [whole.substring(whole.length - 3)];
  final size = currency.lakhs ? 2 : 3;
  for (var end = whole.length - 3; end > 0; end -= size) {
    groups.insert(0, whole.substring(end < size ? 0 : end - size, end));
  }
  return groups.join(',') + (point < 0 ? '' : plain.substring(point));
}

/// Lets a number be typed digit by digit, drops the commas and spaces of a
/// pasted one, and groups money as it goes. Anything else leaves the box as it
/// was.
class _NumberFormatter extends TextInputFormatter {
  _NumberFormatter(int decimals, this._currency)
    : _shape = RegExp(
        decimals == 0 ? r'^\d*$' : '^\\d*(\\.\\d{0,$decimals})?\$',
      );

  final RegExp _shape;
  final CatchCurrency? _currency;
  static final _grouping = RegExp(r'[,\s]');

  static String _plain(String text) => text.replaceAll(_grouping, '');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = _plain(newValue.text);
    if (!_shape.hasMatch(text)) return oldValue;
    final cursor = newValue.selection.end;
    // How many of the number's own characters are before the cursor; the
    // commas around them may move.
    var before = cursor < 0
        ? text.length
        : _plain(newValue.text.substring(0, cursor)).length;
    if (newValue.text.length < oldValue.text.length &&
        text == _plain(oldValue.text) &&
        before > 0) {
      // Only a comma was deleted, and it would come straight back, so the
      // digit before it goes instead.
      text = text.substring(0, before - 1) + text.substring(before);
      before -= 1;
    }
    final shown = _grouped(text, _currency);
    if (shown == newValue.text) return newValue;
    var offset = 0;
    for (var passed = 0; passed < before; offset++) {
      if (shown[offset] != ',') passed++;
    }
    return TextEditingValue(
      text: shown,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
