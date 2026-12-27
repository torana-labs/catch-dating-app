import 'package:country_code_picker/country_code_picker.dart' show codes;

// Countries that share a dial code list it more than once. The number alone
// does not say which one it is, so the most populous stands for the code.
const _sharedDialCodeCountries = {
  '+1': 'US',
  '+7': 'RU',
  '+44': 'GB',
  '+47': 'NO',
  '+61': 'AU',
  '+64': 'NZ',
  '+262': 'RE',
  '+358': 'FI',
  '+500': 'FK',
  '+590': 'GP',
  '+672': 'NF',
};

final Map<String, String> _countries = {
  for (final country in codes) country['dial_code']!: country['code']!,
  ..._sharedDialCodeCountries,
};

/// The ISO code of the country [CountryDialCodePicker] starts on for
/// [dialCode], or null when no country uses it.
String? countryIsoForDialCode(String dialCode) => _countries[dialCode];

/// [phone] with its country code split from the rest, or null when it is not
/// a number that starts with a country's code. Joining the two parts gives
/// [phone] back.
({String dialCode, String number})? splitPhoneNumber(String phone) {
  if (!RegExp(r'^\+\d+$').hasMatch(phone)) return null;
  // Longest first: +1684 is its own code, not +1 and 684.
  for (var end = phone.length < 6 ? phone.length : 6; end > 1; end--) {
    final dialCode = phone.substring(0, end);
    if (_countries.containsKey(dialCode)) {
      return (dialCode: dialCode, number: phone.substring(end));
    }
  }
  return null;
}
