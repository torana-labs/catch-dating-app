import 'package:catch_kernel/country_markets.dart';
import 'package:catch_kernel/currency_names.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The currency something is priced in, picked from the ones the app supports
/// and named in the app's language. A new thing starts in the currency of the
/// organizer's market, which the caller passes as [value].
class CurrencyField extends StatelessWidget with CatchOutlinedField {
  const CurrencyField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.help,
    this.error,
  });

  final String label;

  /// The currency's code, such as "INR".
  final String? value;

  /// Null locks the field.
  final ValueChanged<String>? onChanged;
  final String? help;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final names = currencyNamesIn(Localizations.localeOf(context).languageCode);
    final onChanged = this.onChanged;
    return CatchChoiceField<String>(
      label: label,
      value: value,
      options: [
        for (final currency in supportedCurrencyDefinitions)
          CatchSelectionMenuItem(
            value: currency.code,
            label: names[currency.code] ?? currency.code,
            sublabel: '${currency.code} · ${currency.symbol.trim()}',
          ),
        // One saved before the app dropped it still shows.
        if (value case final code? when !names.containsKey(code))
          CatchSelectionMenuItem(value: code, label: code),
      ],
      onChanged: onChanged == null ? null : (code) => onChanged(code!),
      help: help,
      error: error,
    );
  }
}
