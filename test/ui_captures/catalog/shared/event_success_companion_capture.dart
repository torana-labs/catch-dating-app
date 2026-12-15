// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/domain/event_participation.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/formats/domain/event_success_compatibility_response.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_arrival_mission.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_assignment.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_plan.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_wingman_request.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/event_success/presentation/event_success_companion_screen.dart';
import 'package:catch_dating_app/event_success/presentation/event_success_live_effects_controller.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;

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
];

/// The companion action a capture shows mid-save. The screen reads each
/// action's pending flag, so the capture passes the flag straight in.
enum EventSuccessCompanionMutationCaptureMode {
  selfCheckInPending,
  firstHelloStartPending,
  firstHelloCompletePending,
  compatibilityPending,
  microPodsOptOutPending,
  guidedRotationsOptOutPending,
  wingmanRequestPending,
  feedbackPending,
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
  EventSuccessArrivalMission? arrivalMission,
  DateTime? now,
  Future<void> Function(List<String> answerIds)? onSaveCompatibilityAnswers,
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
    arrivalMission: arrivalMission,
    now: now,
    onSaveCompatibilityAnswers: onSaveCompatibilityAnswers,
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
    ),
  );
}

typedef _Mode = EventSuccessCompanionMutationCaptureMode;
