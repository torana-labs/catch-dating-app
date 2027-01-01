import 'package:catch_platform/phone/phone_dial_codes.dart';

final _internationalPhone = RegExp(r'^\+[1-9]\d{7,14}$');
final _indianPhone = RegExp(r'^\+91\d{10}$');

/// Whether [phone] is empty or a whole number with its country code. An
/// Indian number has exactly ten digits after the code, so a foreign number
/// pasted under +91 is caught.
bool programPhoneReady(String phone) =>
    phone.isEmpty ||
    (phone.startsWith('+91') ? _indianPhone : _internationalPhone).hasMatch(
      phone,
    );

/// The number typed after [dialCode], with the code in front once. A pasted
/// number may repeat the code, and an Indian one may start with the trunk zero;
/// both go. Only India and +1 have a fixed length to tell a repeated code by.
String programPhoneNumber({required String dialCode, required String typed}) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  if (dialCode == '+91') {
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
  } else if (dialCode == '+1' &&
      digits.length == 11 &&
      digits.startsWith('1')) {
    digits = digits.substring(1);
  }
  return '$dialCode$digits';
}

/// [phone] with spaces to read it by: an Indian mobile as +91 98765 43210,
/// any other with a space after its country code.
String programPhoneShown(String phone) {
  final parts = splitPhoneNumber(phone);
  if (parts == null) return phone;
  final mobile = RegExp(r'^[6-9]\d{9}$');
  final number = parts.dialCode == '+91' && mobile.hasMatch(parts.number)
      ? '${parts.number.substring(0, 5)} ${parts.number.substring(5)}'
      : parts.number;
  return '${parts.dialCode} $number';
}
