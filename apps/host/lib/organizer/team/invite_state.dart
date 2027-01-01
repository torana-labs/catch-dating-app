import 'package:catch_platform/errors/backend_error_util.dart';

/// Why someone could not be added.
enum OrganizerInviteFailure {
  /// Nobody with that number has a profile yet.
  noProfile,
  alreadyHere,
  other;

  static OrganizerInviteFailure of(Object error) =>
      switch (backendCallableErrorIdentity(error)?.code) {
        'not-found' => noProfile,
        'already-exists' => alreadyHere,
        _ => other,
      };
}

/// A whole number with its country code. An Indian one has exactly ten digits
/// after the code, so a foreign number pasted under +91 is not sent.
final _whole = RegExp(r'^\+(91\d{10}|(?!91)[1-9]\d{7,14})$');

/// Whether [phone] can be looked up, or sent a message.
bool organizerInvitePhoneReady(String phone) => _whole.hasMatch(phone);

/// The [typed] number as it is sent: as typed when it starts with a plus,
/// otherwise after [dialCode], such as +91. A pasted number may hold the code
/// already, or India's zero in front; both go.
String organizerInvitePhone(String typed, {required String dialCode}) {
  final number = typed.replaceAll(RegExp(r'[^\d+]'), '');
  if (number.startsWith('+')) return number;
  final extra = switch ((dialCode, number.length)) {
    ('+91', 12) when number.startsWith('91') => 2,
    ('+91', 11) when number.startsWith('0') => 1,
    ('+1', 11) when number.startsWith('1') => 1,
    _ => 0,
  };
  return '$dialCode${number.substring(extra)}';
}
