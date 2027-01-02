import 'package:catch_bookings/domain/event_arrival_action.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/companion/event_success_moment_presentation_state.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_arrival_mission.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:flutter/widgets.dart';

@immutable
class EventSuccessCompanionScreenState {
  const EventSuccessCompanionScreenState({
    required this.runtime,
    required this.attendeeMoment,
    required this.presentation,
    required this.attended,
    required this.eventEnded,
    required this.checkInOpen,
    required this.checkInClosed,
    required this.wingmanCandidates,
    required this.revealKind,
    required this.effectKey,
    required this.usePaperShell,
  });

  factory EventSuccessCompanionScreenState.from({
    required AppLocalizations l10n,
    required Event event,
    required EventSuccessPlan plan,
    required UserProfile userProfile,
    required EventParticipation participation,
    required List<PublicProfile> wingmanRequestCandidates,
    required EventSuccessCompatibilityResponse? compatibilityResponse,
    required EventSuccessArrivalMission? arrivalMission,
    required bool arrivalMissionStartAvailable,
    required DateTime now,
  }) {
    final runtime = EventSuccessRuntime(plan: plan, event: event, now: now);
    final attended = participation.status == EventParticipationStatus.attended;
    final eventEnded = !event.endTime.isAfter(now);
    final checkInOpen = isSelfCheckInOpenForParticipationStatus(
      event: event,
      status: participation.status,
      now: now,
    );
    final checkInClosed =
        !attended && !checkInOpen && !event.startTime.isAfter(now);
    final attendeeMoment = runtime.attendeeMoment(
      participationStatus: participation.status,
      checkInOpen: checkInOpen,
      eventEnded: eventEnded,
      compatibilityResponseSaved: compatibilityResponse != null,
      arrivalMissionAssigned: arrivalMission != null,
      arrivalMissionStartAvailable: arrivalMissionStartAvailable,
    );
    final presentation = EventSuccessMomentPresentation.forMoment(
      l10n: l10n,
      event: event,
      plan: plan,
      moment: attendeeMoment,
      attended: attended,
      showSelfCheckIn: attendeeMoment.showSelfCheckIn,
      checkInClosed: checkInClosed,
      eventEnded: eventEnded,
    );
    final effectKey = [
      event.id,
      attendeeMoment.kind.name,
      plan.activeStepIndex,
      plan.revealStatus.name,
      plan.activeRevealRoundIndex,
      attendeeMoment.activeStep?.stage.name,
      attendeeMoment.activeStep?.title,
    ].join(':');

    return EventSuccessCompanionScreenState(
      runtime: runtime,
      attendeeMoment: attendeeMoment,
      presentation: presentation,
      attended: attended,
      eventEnded: eventEnded,
      checkInOpen: checkInOpen,
      checkInClosed: checkInClosed,
      wingmanCandidates: _wingmanCandidatesForViewer(
        viewer: userProfile,
        candidates: wingmanRequestCandidates,
      ),
      revealKind: _revealKindForAttendeeMoment(
        attendeeMoment,
        EventSuccessActivityProfile.forFormat(event.eventFormat).unitOutcome,
      ),
      effectKey: effectKey,
      usePaperShell: _shouldUsePaperCompanionShell(attendeeMoment.kind),
    );
  }

  final EventSuccessRuntime runtime;
  final EventSuccessAttendeeMoment attendeeMoment;
  final EventSuccessMomentPresentation presentation;
  final bool attended;
  final bool eventEnded;
  final bool checkInOpen;

  /// The event is on, and the guest can no longer check in on their phone.
  final bool checkInClosed;
  final List<PublicProfile> wingmanCandidates;
  final EventSuccessRevealAssignmentKind? revealKind;
  final String effectKey;
  final bool usePaperShell;

  String transitionKey(String suffix) =>
      '${attendeeMoment.kind.name}:$suffix:${runtime.plan.activeStepIndex}:'
      '${runtime.plan.revealStatus.name}:'
      '${runtime.plan.activeRevealRoundIndex}';
}

List<PublicProfile> _wingmanCandidatesForViewer({
  required UserProfile viewer,
  required List<PublicProfile> candidates,
}) {
  final interestedIn = viewer.interestedInGenders.toSet();
  if (interestedIn.isEmpty) return const [];
  return [
    for (final candidate in candidates)
      if (candidate.uid != viewer.uid &&
          interestedIn.contains(candidate.gender))
        candidate,
  ];
}

EventSuccessRevealAssignmentKind? _revealKindForAttendeeMoment(
  EventSuccessAttendeeMoment moment,
  EventSuccessUnitOutcome unitOutcome,
) {
  if (moment.showLiveReveal && unitOutcome.hasStandings) {
    return EventSuccessRevealAssignmentKind.standings;
  }
  if (moment.assignmentModuleId ==
      EventSuccessModuleCatalog.guidedRotations.id) {
    return EventSuccessRevealAssignmentKind.rotations;
  }
  if (moment.assignmentModuleId == EventSuccessModuleCatalog.microPods.id) {
    return EventSuccessRevealAssignmentKind.microPods;
  }
  return null;
}

bool _shouldUsePaperCompanionShell(EventSuccessAttendeeMomentKind kind) {
  return switch (kind) {
    EventSuccessAttendeeMomentKind.preArrival ||
    EventSuccessAttendeeMomentKind.selfCheckIn => true,
    _ => false,
  };
}
