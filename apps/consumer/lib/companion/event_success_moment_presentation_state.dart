import 'package:catch_consumer_app/companion/event_success_live_effects_controller.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_platform/schema_contracts/generated/event_success_moment_presentations.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class EventSuccessMomentPresentation {
  EventSuccessMomentPresentation({
    this.stageLabel,
    required this.headline,
    required this.body,
    required this.privacyLine,
    required this.icon,
    required this.choreography,
    this.effectKind,
    EventSuccessAmbientBed? ambientBed,
  }) : ambientBed =
           ambientBed ??
           _eventSuccessAmbientBedForId(choreography.ambientBedId);

  /// Which part of the event this is, in a live step; null elsewhere, where
  /// the headline already says it.
  final String? stageLabel;
  final String headline;
  final String body;
  final String privacyLine;
  final IconData icon;
  final EventSuccessMomentPresentationContract choreography;
  final EventSuccessLiveEffectKind? effectKind;
  final EventSuccessAmbientBed ambientBed;

  static EventSuccessMomentPresentation forMoment({
    required AppLocalizations l10n,
    required Event event,
    required EventSuccessPlan plan,
    required EventSuccessAttendeeMoment moment,
    required bool attended,
    required bool showSelfCheckIn,
    required bool eventEnded,
  }) {
    final step = moment.activeStep;
    final choreography = eventSuccessMomentPresentationFor(moment.kind.name);
    return switch (moment.kind) {
      EventSuccessAttendeeMomentKind.preArrival => EventSuccessMomentPresentation(
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourEventGuideIs,
        body: l10n.eventCompanionBeforeCheckIn,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyPreEventDetailsStay,
        icon: CatchIcons.eventConfirmed,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.liveEntry,
      ),
      EventSuccessAttendeeMomentKind.selfCheckIn => EventSuccessMomentPresentation(
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyCheckInWhenYou,
        body:
            l10n.eventSuccessEventSuccessCompanionScreenStateBodyOneTapTellsThe,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyCheckInOnlyUpdates,
        icon: CatchIcons.qrCode,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.liveEntry,
      ),
      EventSuccessAttendeeMomentKind.firstHelloCheckIn =>
        EventSuccessMomentPresentation(
          headline: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourFirstArrivalMission,
          body: l10n
              .eventSuccessEventSuccessCompanionScreenStateBodyFindOnePersonAsk,
          privacyLine: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyThisChecksYouIn,
          icon: CatchIcons.wave,
          choreography: choreography,
          effectKind: EventSuccessLiveEffectKind.liveEntry,
        ),
      EventSuccessAttendeeMomentKind.compatibilityQuestionnaire =>
        EventSuccessMomentPresentation(
          headline: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyAddAFewClues,
          body: l10n
              .eventSuccessEventSuccessCompanionScreenStateBodyQuickAnswersHelpCatch,
          privacyLine: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyHostsDoNotSee,
          icon: CatchIcons.filters,
          choreography: choreography,
          effectKind: EventSuccessLiveEffectKind.liveEntry,
        ),
      EventSuccessAttendeeMomentKind.liveStepContext =>
        EventSuccessMomentPresentation(
          stageLabel: step?.stage.label,
          headline:
              step?.title ??
              l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyFollowTheHostFor,
          body: moment.phoneAway
              ? l10n.eventSuccessEventSuccessCompanionScreenStateBodyPhoneAway
              : step?.attendeeExperience ??
                    l10n.eventSuccessEventSuccessCompanionScreenStateBodyTheHostIsPacing,
          privacyLine: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyEveryoneSeesTheSame,
          icon: CatchIcons.location,
          choreography: choreography,
          // Phones are away: no haptic, sound or ambient bed until the next
          // planned stop or the finish.
          effectKind: moment.phoneAway
              ? null
              : EventSuccessLiveEffectKind.stepChange,
          ambientBed: moment.phoneAway ? EventSuccessAmbientBed.silent : null,
        ),
      EventSuccessAttendeeMomentKind.socialPrompt => EventSuccessMomentPresentation(
        stageLabel: step?.stage.label,
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyAFreshPromptJust,
        body:
            step?.attendeeExperience ??
            l10n.eventSuccessEventSuccessCompanionScreenStateBodyUseItIfThe,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyPromptsAreSharedGuidance,
        icon: CatchIcons.chat,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.stepChange,
      ),
      EventSuccessAttendeeMomentKind.conversationCues =>
        EventSuccessMomentPresentation(
          stageLabel: step?.stage.label,
          headline: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyPickACueAnd,
          body:
              step?.attendeeExperience ??
              l10n.eventSuccessEventSuccessCompanionScreenStateBodyTheseAreLightNudges,
          privacyLine: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyConversationCuesAreSuggestions,
          icon: CatchIcons.conversations,
          choreography: choreography,
          effectKind: EventSuccessLiveEffectKind.stepChange,
        ),
      EventSuccessAttendeeMomentKind.assignment => EventSuccessMomentPresentation(
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourAssignmentIsReady,
        body: l10n.eventSuccessEventSuccessCompanionScreenStateBodyUseItAsA,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyOnlyYourOwnAssignment,
        icon: CatchIcons.people,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.stepChange,
      ),
      EventSuccessAttendeeMomentKind.liveReveal => EventSuccessMomentPresentation(
        headline: _revealHeroHeadline(moment, plan),
        body: l10n
            .eventSuccessEventSuccessCompanionScreenStateBodyTheHostControlsThe,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourDetailsStayHidden,
        icon: CatchIcons.instant,
        choreography: choreography,
        effectKind: _revealHeroEffect(plan),
        // Cinematic owns the soundscape during anticipation/climax; the bed
        // resumes from the next moment's vibe.
      ),
      EventSuccessAttendeeMomentKind.wingmanRequest => EventSuccessMomentPresentation(
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyAskForOneSpecific,
        body: l10n
            .eventSuccessEventSuccessCompanionScreenStateBodyChooseSomeoneYouWant,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyOnlyTheHostSees,
        icon: CatchIcons.support,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.stepChange,
      ),
      EventSuccessAttendeeMomentKind.postEvent => EventSuccessMomentPresentation(
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourAfterglowIsReady,
        body: l10n
            .eventSuccessEventSuccessCompanionScreenStateBodyKeepTheUsefulParts,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyThisRecapIsPrivate,
        icon: CatchIcons.night,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.guideComplete,
      ),
      EventSuccessAttendeeMomentKind.none => EventSuccessMomentPresentation(
        headline: _heroOrientationLine(
          attended: attended,
          showSelfCheckIn: showSelfCheckIn,
          eventEnded: eventEnded,
        ),
        body: l10n
            .eventSuccessEventSuccessCompanionScreenStateBodyTheHostIsRunning,
        privacyLine: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyCatchOnlyShowsThe,
        icon: CatchIcons.event,
        choreography: choreography,
        effectKind: attended ? EventSuccessLiveEffectKind.liveEntry : null,
        ambientBed: _eventSuccessAmbientBedForId(
          eventEnded
              ? choreography.ambientBedWhenEventEndedId ??
                    choreography.ambientBedId
              : choreography.ambientBedId,
        ),
      ),
    };
  }
}

EventSuccessAmbientBed _eventSuccessAmbientBedForId(String id) => switch (id) {
  'theatrical' => EventSuccessAmbientBed.theatrical,
  'pulse' => EventSuccessAmbientBed.pulse,
  'sunrise' => EventSuccessAmbientBed.sunrise,
  'silent' => EventSuccessAmbientBed.silent,
  _ => throw StateError('Unsupported Event Success ambient bed id: $id'),
};

String _revealHeroHeadline(
  EventSuccessAttendeeMoment moment,
  EventSuccessPlan plan,
) {
  if (plan.revealStatus == EventSuccessRevealStatus.revealed) {
    if (moment.assignmentModuleId ==
        EventSuccessModuleCatalog.guidedRotations.id) {
      return 'Your partners are ready.';
    }
    return 'Your group is ready.';
  }
  if (moment.assignmentModuleId ==
      EventSuccessModuleCatalog.guidedRotations.id) {
    return 'Your next partner is coming up.';
  }
  return 'Your group is coming up.';
}

EventSuccessLiveEffectKind _revealHeroEffect(EventSuccessPlan plan) {
  if (plan.revealStatus == EventSuccessRevealStatus.revealed) {
    return EventSuccessLiveEffectKind.assignmentRevealed;
  }
  return EventSuccessLiveEffectKind.countdownStart;
}

String _heroOrientationLine({
  required bool attended,
  required bool showSelfCheckIn,
  required bool eventEnded,
}) {
  if (attended && eventEnded) {
    return 'Thanks for coming.';
  }
  if (attended) {
    return 'You’re in.';
  }
  if (showSelfCheckIn) {
    return 'Glad you’re coming. Check in when you get there.';
  }
  return 'Glad you’re coming. Come back here when check-in opens.';
}
