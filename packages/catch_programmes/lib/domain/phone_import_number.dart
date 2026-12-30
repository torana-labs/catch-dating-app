/// What a number saved in the phone's contacts can be used for.
enum PhoneImportNumberKind {
  /// Whole, and not known to be a landline.
  usable,

  /// An Indian landline: whole, but it takes no messages.
  landline,

  /// Fewer digits than an Indian number has.
  short,

  /// No country code, and none to take for granted.
  countryCode,

  /// Not a number anyone could be reached on.
  unreadable,
}

/// India's dial code: the home country of a wedding held on Indian time.
const indiaDialCode = '+91';

/// An area code written apart, like 0731 400 0000. Mobiles start with the same
/// digits as some of them, so this is the only sign.
final _areaCode = RegExp(r'^\(?0[1-9]\d{1,3}\)?[\s-]');

/// [raw] as it is saved in a contact, as a whole number with its country code
/// when it can be one. A number without a code takes [homeDialCode], which is
/// India's or nothing, as people there leave it out or write a zero.
({String? e164, PhoneImportNumberKind kind}) readPhoneImportNumber(
  String raw, {
  String? homeDialCode,
}) {
  final trimmed = raw.trim();
  var digits = trimmed.replaceAll(RegExp(r'\D'), '');
  final foreign = trimmed.startsWith('+') || digits.startsWith('00');
  if (foreign) {
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (!digits.startsWith('91')) {
      return RegExp(r'^[1-9]\d{6,14}$').hasMatch(digits)
          ? (e164: '+$digits', kind: PhoneImportNumberKind.usable)
          : (e164: null, kind: PhoneImportNumberKind.unreadable);
    }
    digits = digits.substring(2);
  } else if (homeDialCode != indiaDialCode) {
    return (e164: null, kind: PhoneImportNumberKind.countryCode);
  } else if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  }
  if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (digits.length < 10) {
    return (e164: null, kind: PhoneImportNumberKind.short);
  }
  if (digits.length > 10) {
    return (e164: null, kind: PhoneImportNumberKind.unreadable);
  }
  return (
    e164: '$indiaDialCode$digits',
    kind: RegExp('^[1-5]').hasMatch(digits) || _areaCode.hasMatch(trimmed)
        ? PhoneImportNumberKind.landline
        : PhoneImportNumberKind.usable,
  );
}
