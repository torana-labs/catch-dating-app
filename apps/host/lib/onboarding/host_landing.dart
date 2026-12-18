import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/programmes/domain/host_work_assignment.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_landing.g.dart';

/// Where Host sends a signed-in account once it knows what the account runs.
enum HostLanding {
  /// The account operates an organizer: Today is its home.
  today,

  /// The account only has event or program duties: its work list.
  work,

  /// The account runs nothing yet: "How will you host?".
  start,
}

/// The landing for an account that operates [organizers] and holds [work].
///
/// Team membership without an operable organizer (a removal still syncing)
/// stays on Today, whose empty state covers it.
HostLanding hostLandingFor({
  required List<Organizer> organizers,
  required HostWorkAssignments work,
}) {
  if (organizers.isNotEmpty) return HostLanding.today;
  return switch (work.shellEntry) {
    HostWorkShellEntry.workShell => HostLanding.work,
    HostWorkShellEntry.none => HostLanding.start,
    HostWorkShellEntry.managerShell => HostLanding.today,
  };
}

/// Whether Host has already sent [uid] to its landing this session.
///
/// Host routes there once, after sign-in or at launch. "How will you host?"
/// is a place to arrive, not a lock: leaving it for Today stays on Today's
/// empty state until the next session.
@riverpod
class HostLandingRouted extends _$HostLandingRouted {
  @override
  bool build(String uid) {
    ref.retainForCurrentSession();
    return false;
  }

  void markRouted() {
    if (state) return;
    state = true;
  }
}

/// The signed-in account's verified number, as an organizer would type it to
/// add the account to a team; null while signed out or without a number.
///
/// The number is a detail of the join panel: it stays hidden, with its share
/// button, until the auth read answers, and the panel's note still tells the
/// person what to do without it.
@riverpod
String? hostSignedInPhone(Ref ref) {
  final user = catchAsyncStateFromAsyncValue(
    ref.watch(authStateChangesProvider),
  );
  final number = user.value?.phoneNumber?.trim();
  return number == null || number.isEmpty ? null : number;
}
