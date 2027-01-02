import 'package:catch_bookings/data/guest_event_cards_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_pages/event/event_entry_controller.dart';
import 'package:catch_payments/data/host_membership_repository.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_safety/data/safety_notice_repository.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// What the reads beside a screen's subject answer when a capture says
/// nothing about them: the guest is signed in, and has no memberships, past
/// events, notices or Cross Paths answers.
///
/// Without an answer the read fails, and the app says that some of the screen
/// didn't load. A read that is a screen's subject does not belong here: a
/// capture that forgets it has to fail.
List<Override> _quietReads() => [
  firebaseAuthProvider.overrideWithValue(
    MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'capture-quiet-guest'),
    ),
  ),
  watchPublishedHostMembershipPlansProvider.overrideWith(
    (ref, organizerId) => Stream.value(const []),
  ),
  watchMyHostMembershipsProvider.overrideWith(
    (ref, uid) => Stream.value(const []),
  ),
  watchCrossPathsEventConsentProvider.overrideWith(
    (ref, request) => Stream.value(null),
  ),
  watchAttendedEventCardsProvider.overrideWith(
    (ref, uid) => Stream.value(const []),
  ),
  watchSafetyNoticesProvider.overrideWith((ref, uid) => Stream.value(const [])),
  eventEntryControllerProvider.overrideWith2((_) => _NoTeam()),
];

/// An event people join one by one.
final class _NoTeam extends EventEntryController {
  @override
  Future<EventEntryView> build(
    String eventId, {
    required bool booked,
    String? invitedTo,
  }) async => const EventEntryView(
    kind: EventEntryKind.person,
    holdsPlace: false,
    open: false,
  );
}

/// [entry] with [_quietReads] behind its own answers, which always win.
ScreenCaptureEntry withQuietReads(ScreenCaptureEntry entry) =>
    entry.withAnswersBehind(_quietReads());
