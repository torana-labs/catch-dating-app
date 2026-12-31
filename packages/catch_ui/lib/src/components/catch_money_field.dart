import 'dart:math' as math;

import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_currency.dart';
import 'package:catch_ui/src/components/catch_number_field.dart';
import 'package:material_ui/material_ui.dart';

/// An amount of money a person types, after its currency's sign and with its
/// digits grouped as it is typed: "₹1,48,000".
///
/// [amount] and what [onChanged] reports count the currency's smallest coin, so
/// ₹499 is 49900 and no amount is ever rounded. An empty box is null, which is
/// not the same as free. The decimals follow the currency: a yen has none.
class CatchMoneyField extends StatelessWidget with CatchOutlinedField {
  const CatchMoneyField({
    super.key,
    required this.label,
    required this.currency,
    required this.amount,
    required this.onChanged,
    this.field,
    this.help,
    this.error,
    this.optional = false,
  });

  final String label;
  final CatchCurrency currency;
  final int? amount;

  /// Null locks the field.
  final ValueChanged<int?>? onChanged;
  final Object? field;
  final String? help;
  final String? error;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final coins = math.pow(10, currency.decimals);
    final amount = this.amount;
    final onChanged = this.onChanged;
    return CatchNumberField.prefixed(
      label: label,
      currency: currency,
      value: amount == null ? null : amount / coins,
      onChanged: onChanged == null
          ? null
          : (typed) =>
                onChanged(typed == null ? null : (typed * coins).round()),
      field: field,
      help: help,
      error: error,
      optional: optional,
    );
  }
}
