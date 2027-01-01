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

/// Enough digits are typed to look someone up.
bool organizerInvitePhoneReady(String typed) =>
    typed.replaceAll(RegExp(r'\D'), '').length >= 6;

/// The [typed] number as it is sent: as typed when it starts with a plus,
/// otherwise after [dialCode], such as +91, which a pasted number may already
/// hold.
String organizerInvitePhone(String typed, {required String dialCode}) {
  final number = typed.replaceAll(RegExp(r'[\s().-]'), '');
  if (number.startsWith('+')) return number;
  final code = dialCode.replaceAll('+', '');
  final repeated =
      number.startsWith(code) &&
      number.length > 10 &&
      number.length - code.length >= 8;
  return repeated ? '+$number' : '$dialCode$number';
}
