import 'package:catch_platform/errors/backend_error_util.dart';

/// Why someone could not be added.
enum OrganizerInviteFailure {
  /// Nobody with that number has an Outmore profile yet.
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

/// The [typed] number as the invite sends it: as typed when it starts with a
/// plus, otherwise after the organizer's [dialCode], such as +91.
String organizerInvitePhone(String typed, {required String dialCode}) {
  final number = typed.replaceAll(RegExp(r'[\s-]'), '');
  return number.startsWith('+') ? number : '$dialCode$number';
}
