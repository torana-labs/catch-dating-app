final _internationalPhone = RegExp(r'^\+[1-9]\d{7,14}$');

/// Whether [phone] is empty or a whole number with its country code.
bool programPhoneReady(String phone) =>
    phone.isEmpty || _internationalPhone.hasMatch(phone);

/// The number typed after [dialCode], with the code in front once. A pasted
/// Indian number may repeat the code or start with the trunk zero; both go.
String programPhoneNumber({required String dialCode, required String typed}) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  if (dialCode == '+91') {
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
  }
  return '$dialCode$digits';
}
