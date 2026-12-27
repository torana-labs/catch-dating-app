import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_platform/phone/country_dial_code_picker.dart';
import 'package:catch_platform/phone/phone_dial_codes.dart';
import 'package:material_ui/material_ui.dart';

/// The dial code in the sign-in phone field: it opens the country list.
///
/// It binds the sign-in data (the country for a dial code, the pinned markets
/// and the search line) to the platform's [CountryDialCodePicker].
class PhoneCountryCodePicker extends StatelessWidget {
  const PhoneCountryCodePicker({
    super.key,
    required this.countryCode,
    required this.onChanged,
    this.enabled = true,
    this.embedded = false,
  });

  final String countryCode;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final bool embedded;

  @override
  Widget build(BuildContext context) => CountryDialCodePicker(
    key: AuthFormKeys.countryCode,
    dialCode: countryCode,
    countryIso: countryIsoForDialCode(countryCode) ?? defaultCountryIsoCode,
    favorites: supportedCountryPickerFavorites,
    searchHint: context.l10n.authSearchCountryHint,
    onChanged: onChanged,
    enabled: enabled,
    embedded: embedded,
  );
}
