import 'package:catch_platform/phone/phone_dial_codes.dart';

final _internationalPhone = RegExp(r'^\+[1-9]\d{7,14}$');

/// Countries whose numbers have one length. India also has toll-free numbers
/// of eleven digits, such as 1800 123 4567.
final _lengths = {
  '+91': RegExp(r'^\+91(\d{10}|18[06]0\d{7})$'),
  '+1': RegExp(r'^\+1\d{10}$'),
};

/// Countries whose numbers keep their first zero from abroad. Anywhere else it
/// is only dialled at home, and goes after the country's code.
const _keepZero = {
  '+39', '+378', '+225', '+226', '+229', '+242', //
};

/// Whether [phone] is empty or a whole number with its country code. Where a
/// country's numbers have one length, a foreign number pasted under its code
/// is caught.
bool emptyOrWholePhone(String phone) {
  if (phone.isEmpty) return true;
  for (final MapEntry(key: code, value: whole) in _lengths.entries) {
    if (phone.startsWith(code)) return whole.hasMatch(phone);
  }
  return _internationalPhone.hasMatch(phone);
}

/// The number typed after [dialCode], with the code in front once. A number
/// typed the way it is dialled at home loses its first zero, or the one that
/// starts an American number, and an Indian or British one its code when that is
/// there twice.
String wholePhoneNumber({required String dialCode, required String typed}) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  // Dialled from abroad: the country's own code follows the two zeros.
  if (digits.startsWith('00') && digits.length > 2) {
    return '+${digits.substring(2)}';
  }
  final national = dialCode.substring(1);
  if ((!_keepZero.contains(dialCode) &&
          digits.length > 1 &&
          digits.startsWith('0')) ||
      (dialCode == '+1' && digits.length == 11 && digits.startsWith('1'))) {
    digits = digits.substring(1);
  } else if ((dialCode == '+91' || dialCode == '+44') &&
      digits.length == 12 &&
      digits.startsWith(national)) {
    digits = digits.substring(2);
  }
  return '$dialCode$digits';
}

/// [phone] with spaces to read it by: an Indian mobile as +91 98765 43210,
/// any other with a space after its country code.
String shownPhoneNumber(String phone) {
  final parts = splitPhoneNumber(phone);
  if (parts == null) return phone;
  final mobile = RegExp(r'^[6-9]\d{9}$');
  final number = parts.dialCode == '+91' && mobile.hasMatch(parts.number)
      ? '${parts.number.substring(0, 5)} ${parts.number.substring(5)}'
      : parts.number;
  return '${parts.dialCode} $number';
}
