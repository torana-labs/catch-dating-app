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
