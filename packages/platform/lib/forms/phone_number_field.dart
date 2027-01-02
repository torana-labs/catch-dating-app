import 'package:catch_kernel/country_markets.dart';
import 'package:catch_kernel/phone_countries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A phone number as two parts: a country's dial code and what follows it.
typedef PhoneParts = ({String dialCode, String number});

/// A phone number anywhere in the world: the kit's phone field with every
/// country named in the app's language, the ones the app serves first.
///
/// Countries can share a dial code, so it keeps the one that was picked while
/// the code stays its own.
class PhoneNumberField extends StatefulWidget with CatchOutlinedField {
  const PhoneNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.field,
    this.help,
    this.error,
    this.optional = false,
    this.autofocus = false,
    this.onDone,
  });

  final String label;
  final PhoneParts value;

  /// Null locks the field.
  final ValueChanged<PhoneParts>? onChanged;

  /// What the form calls this field; see `CatchFormScope`.
  final Object? field;
  final String? help;
  final String? error;
  final bool optional;
  final bool autofocus;
  final VoidCallback? onDone;

  @override
  State<PhoneNumberField> createState() => _PhoneNumberFieldState();
}

class _PhoneNumberFieldState extends State<PhoneNumberField> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (:dialCode, :number) = widget.value;
    final onChanged = widget.onChanged;
    final onDone = widget.onDone;
    final names = countryNamesIn(Localizations.localeOf(context).languageCode);
    return CatchPhoneField(
      label: widget.label,
      number: number,
      dialCode: dialCode,
      country: countryDialCodes[_picked] == dialCode
          ? _picked
          : countryIsoForDialCode(dialCode),
      countries: [
        for (final MapEntry(key: iso, value: name) in names.entries)
          CatchSelectionMenuItem(
            value: iso,
            label: '$name (${countryDialCodes[iso]})',
            searchTerms: [iso],
          ),
      ],
      pinned: supportedCountryPickerFavorites,
      countryLabel: l10n.authCountryCodeTitle,
      example: l10n.authPhoneFieldPlaceholder,
      onChanged: onChanged == null
          ? null
          : (number) => onChanged(
              // A pasted number may bring its own country.
              splitPhoneNumber(number) ?? (dialCode: dialCode, number: number),
            ),
      onCountry: (iso) {
        setState(() => _picked = iso);
        onChanged?.call((dialCode: countryDialCodes[iso]!, number: number));
      },
      field: widget.field,
      help: widget.help,
      error: widget.error,
      optional: widget.optional,
      autofocus: widget.autofocus,
      onDone: onDone == null ? null : (_) => onDone(),
    );
  }
}
