import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_field_limits.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/field_currency.dart';
import 'package:catch_platform/forms/saved_when_left.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One of the two amounts a price that follows demand needs.
class HostDemandAmountField extends StatelessWidget with CatchOutlinedField {
  const HostDemandAmountField({
    super.key,
    required this.label,
    required this.amount,
    required this.currency,
    required this.onSave,
  });

  final String label;
  final int? amount;
  final String currency;
  final ValueChanged<int?> onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SavedWhenLeft<int?>(
      value: amount,
      onSave: onSave,
      problem: (amount) => switch (amount) {
        null => l10n.sharedValidationRequired,
        0 => l10n.sharedValidationMinimumOne,
        final amount when amount > createHighestPriceMinor =>
          l10n.hostCreatePriceTooHigh(
            price: EventFormatters.priceInPaise(
              createHighestPriceMinor,
              currencyCode: currency,
            ),
          ),
        _ => null,
      },
      builder: (amount, onChanged, error) => CatchMoneyField(
        // No contract: the highest price is checked above.
        label: label,
        currency: fieldCurrency(currency),
        amount: amount,
        onChanged: onChanged,
        error: error,
      ),
    );
  }
}
