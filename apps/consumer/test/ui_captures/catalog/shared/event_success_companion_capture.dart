// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_bookings/domain/event_check_in_qr_payload.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_consumer_app/companion/event_success_live_effects_controller.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_live/domain/event_success_arrival_mission.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_live/domain/event_success_wingman_request.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:material_ui/material_ui.dart';

class NoopEventSuccessLiveEffectsController
    extends EventSuccessLiveEffectsController {
  @override
  Future<void> play(EventSuccessLiveEffectKind kind) async {}

  @override
  Future<void> playAmbientBed(EventSuccessAmbientBed bed) async {}

  @override
  Future<void> stopAmbientBed() async {}

  @override
  Future<void> dispose() async {}
}

List<Object> eventSuccessCompanionProviderOverrides() => [
  uidProvider.overrideWithValue(
    const AsyncData<String?>(EventSuccessCompanionFixtures.viewerUid),
  ),
  eventSuccessLiveEffectsControllerProvider.overrideWith(
    (ref) => NoopEventSuccessLiveEffectsController(),
  ),
  eventTicketCodeCapture,
];

/// The guest's own signed ticket, which the companion draws as a QR code.
final eventTicketCodeCapture = eventTicketCodeProvider.overrideWith(
  (ref, eventId) => Future.value(
    EventTicketQrPayload(eventId: eventId, ticketCode: 'TK-0001-AA'),
  ),
);

/// The companion action a capture shows mid-save, or failed. The screen reads
/// each action's state, so the capture passes it straight in.
enum EventSuccessCompanionMutationCaptureMode {
  selfCheckInPending,
  firstHelloStartPending,
  firstHelloCompletePending,
  compatibilityPending,
  microPodsOptOutPending,
  guidedRotationsOptOutPending,
  wingmanRequestPending,
  feedbackPending,
  feedbackError,
}

Widget eventSuccessCompanionCapture({
  Event? event,
  EventSuccessPlan? plan,
  EventParticipation? participation,
  List<PublicProfile> wingmanRequestCandidates = const [],
  EventSuccessWingmanRequest? wingmanRequest,
  EventSuccessCompatibilityResponse? compatibilityResponse,
  EventSuccessFeedback? existingFeedback,
  EventSuccessAssignment? assignment,
  List<PublicProfile> assignmentPeerProfiles = const [],
  bool assignmentPeersLoading = false,
  bool microPodsOptedOut = false,
  EventSuccessAssignment? rotationAssignment,
  List<PublicProfile> rotationPeerProfiles = const [],
  bool rotationPeersLoading = false,
  bool guidedRotationsOptedOut = false,
  EventSuccessStandings? standings,
  EventSuccessArrivalMission? arrivalMission,
  DateTime? now,
  Future<void> Function()? onStartArrivalMission,
  Future<void> Function(EventSuccessArrivalMission mission, String answerId)?
  onCompleteArrivalMission,
  VoidCallback? onSkipArrivalMission,
  EventSuccessCompanionMutationCaptureMode? mutationMode,
}) {
  final resolvedEvent = event ?? EventSuccessCompanionFixtures.socialEvent;
  return EventSuccessCompanionScreen(
    event: resolvedEvent,
    plan: plan ?? EventSuccessCompanionFixtures.basePlan,
    userProfile: EventSuccessCompanionFixtures.viewer,
    participation:
        participation ??
        EventSuccessCompanionFixtures.signedUpParticipation(
          event: resolvedEvent,
        ),
    wingmanRequestCandidates: wingmanRequestCandidates,
    wingmanRequest: wingmanRequest,
    compatibilityResponse: compatibilityResponse,
    existingFeedback: existingFeedback,
    assignment: assignment,
    assignmentPeerProfiles: assignmentPeerProfiles,
    assignmentPeersLoading: assignmentPeersLoading,
    microPodsOptedOut: microPodsOptedOut,
    rotationAssignment: rotationAssignment,
    rotationPeerProfiles: rotationPeerProfiles,
    rotationPeersLoading: rotationPeersLoading,
    guidedRotationsOptedOut: guidedRotationsOptedOut,
    standings: standings,
    arrivalMission: arrivalMission,
    now: now,
    onSaveCompatibilityAnswers: (_) async {},
    onStartArrivalMission: onStartArrivalMission,
    onCompleteArrivalMission: onCompleteArrivalMission,
    onSkipArrivalMission: onSkipArrivalMission,
    compatibilityActionState: CompatibilityQuestionnaireActionState(
      isSaving: mutationMode == _Mode.compatibilityPending,
    ),
    firstHelloActionState: FirstHelloActionState(
      startPending: mutationMode == _Mode.firstHelloStartPending,
      completePending: mutationMode == _Mode.firstHelloCompletePending,
      skipPending: mutationMode == _Mode.selfCheckInPending,
    ),
    selfCheckInActionState: SelfCheckInActionState(
      isCheckingIn: mutationMode == _Mode.selfCheckInPending,
    ),
    isSavingMicroPodsOptOut: mutationMode == _Mode.microPodsOptOutPending,
    isSavingGuidedRotationsOptOut:
        mutationMode == _Mode.guidedRotationsOptOutPending,
    wingmanActionState: WingmanRequestActionState(
      isSaving: mutationMode == _Mode.wingmanRequestPending,
    ),
    feedbackActionState: EventSuccessFeedbackActionState(
      isSaving: mutationMode == _Mode.feedbackPending,
      error: mutationMode == _Mode.feedbackError
          ? StateError('Capture feedback failed')
          : null,
    ),
  );
}

typedef _Mode = EventSuccessCompanionMutationCaptureMode;
