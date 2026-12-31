import 'package:catch_kernel/country_markets.dart';
import 'package:catch_kernel/phone_countries.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The dial code in the sign-in phone field: it opens the country list.
///
/// It names every country in the app's language and pins the ones the
/// app serves. Countries can share a dial code, so it keeps the one that was
/// picked while the code stays its own.
class PhoneCountryCodePicker extends StatefulWidget {
  const PhoneCountryCodePicker({
    super.key,
    required this.countryCode,
    required this.onChanged,
    this.enabled = true,
  });

  /// The dial code, such as "+91".
  final String countryCode;

  /// Receives the dial code of the country picked.
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  State<PhoneCountryCodePicker> createState() => _PhoneCountryCodePickerState();
}

class _PhoneCountryCodePickerState extends State<PhoneCountryCodePicker> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final code = widget.countryCode;
    final names = countryNamesIn(Localizations.localeOf(context).languageCode);
    return CatchFieldCountryCodePicker(
      key: AuthFormKeys.countryCode,
      title: l10n.authCountryCodeTitle,
      dialCode: code,
      country: countryDialCodes[_picked] == code
          ? _picked
          : countryIsoForDialCode(code),
      countries: [
        for (final MapEntry(key: iso, value: name) in names.entries)
          CatchSelectionMenuItem(
            value: iso,
            label: '$name (${countryDialCodes[iso]})',
            searchTerms: [iso],
          ),
      ],
      pinned: supportedCountryPickerFavorites,
      searchHint: l10n.authSearchCountryHint,
      noMatches: l10n.authNoCountryMatches,
      onChanged: widget.enabled
          ? (iso) {
              setState(() => _picked = iso);
              widget.onChanged(countryDialCodes[iso]!);
            }
          : null,
    );
  }
}
