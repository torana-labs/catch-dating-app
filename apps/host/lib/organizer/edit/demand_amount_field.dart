import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/forms/saved_when_left.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One of the two amounts a price that follows demand needs.
class HostDemandAmountField extends StatelessWidget with CatchOutlinedField {
  const HostDemandAmountField({
    super.key,
    required this.field,
    required this.label,
    required this.amount,
    required this.currency,
    required this.onSave,
  });

  /// What the form calls it.
  final Object field;
  final String label;
  final int? amount;
  final String currency;
  final ValueChanged<int?> onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final most = CatchFormScope.limitsOf(context, field).max!.toInt();
    return SavedWhenLeft<int?>(
      value: amount,
      onSave: onSave,
      problem: (amount) => switch (amount) {
        null => l10n.sharedValidationRequired,
        0 => l10n.sharedValidationMinimumOne,
        final amount when amount > most => l10n.coreCatchFieldAtMost(
          max: EventFormatters.priceInPaise(most, currencyCode: currency),
        ),
        _ => null,
      },
      builder: (amount, onChanged, error) => CatchMoneyField(
        // No contract: the page that names it hands in its limits.
        field: field,
        label: label,
        currency: fieldCurrency(currency),
        amount: amount,
        onChanged: onChanged,
        error: error,
      ),
    );
  }
}
