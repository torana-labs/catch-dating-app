import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/forms/saved_when_left.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The same limits an event's own price has; new events may also have none.
final _limits = {
  CreateField.price: createFieldLimits[CreateField.price]!.whenGiven,
};

/// An amount new events start with, saved once its box is left.
class HostEventDefaultPriceField extends StatelessWidget
    with CatchOutlinedField {
  const HostEventDefaultPriceField({
    super.key,
    required this.label,
    required this.amount,
    required this.currency,
    required this.onSave,
    this.required = false,
    this.help,
  });

  final String label;

  /// In [currency]'s smallest coin; null while none is set.
  final int? amount;
  final String currency;

  /// Null locks the field.
  final ValueChanged<int?>? onSave;

  /// An empty box, or nothing at all, is not an answer.
  final bool required;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: _limits,
      child: SavedWhenLeft<int?>(
        value: amount,
        onSave: onSave,
        problem: (amount) => switch (amount) {
          null when required => l10n.sharedValidationRequired,
          0 when required => l10n.sharedValidationMinimumOne,
          final amount? when amount > createHighestPriceMinor =>
            l10n.hostCreatePriceTooHigh(
              price: EventFormatters.priceInPaise(
                createHighestPriceMinor,
                currencyCode: currency,
              ),
            ),
          _ => null,
        },
        builder: (amount, onChanged, error) => CatchMoneyField(
          field: CreateField.price,
          label: label,
          currency: fieldCurrency(currency),
          amount: amount,
          onChanged: onChanged,
          help: help,
          error: error,
        ),
      ),
    );
  }
}
