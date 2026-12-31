// Marketing capture `guest_checked_in_quiz`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/event_success_companion_capture.dart';

/// A guest checked in at a Tuesday quiz: their team, their table and who is
/// at it.
final guestCheckedInQuizCapture = ScreenCaptureEntry(
  id: 'guest_checked_in_quiz',
  routeIds: const <String>['eventSuccessCompanionScreen'],
  device: CaptureDevice.genericPhone,
  marketingFixtureKeys: const <String>[
    'hostMarketingIndia.guest.checkedInQuiz',
  ],
  providerOverrides: eventSuccessCompanionProviderOverrides(),
  builder: (context) => eventSuccessCompanionCapture(
    event: EventSuccessCompanionFixtures.quizEvent,
    plan: EventSuccessCompanionFixtures.quizPlan,
    participation: EventSuccessCompanionFixtures.attendedParticipation(
      event: EventSuccessCompanionFixtures.quizEvent,
    ),
    assignment: EventSuccessCompanionFixtures.quizTeamAssignment,
    assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
    now: EventSuccessCompanionFixtures.quizStart.subtract(
      const Duration(minutes: 5),
    ),
  ),
);
