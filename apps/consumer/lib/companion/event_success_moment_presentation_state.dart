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
    required this.badgeLabel,
    required this.headline,
    required this.body,
    this.privacyLine,
    required this.icon,
    required this.choreography,
    this.effectKind,
    EventSuccessAmbientBed? ambientBed,
  }) : ambientBed =
           ambientBed ??
           _eventSuccessAmbientBedForId(choreography.ambientBedId);

  final String badgeLabel;
  final String headline;
  final String body;

  /// Who can see what the moment shows. Null when it shows nothing personal.
  final String? privacyLine;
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
        badgeLabel: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyBeforeArrival,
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
        badgeLabel: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyArrivalCue,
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
          badgeLabel: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyFirstHello,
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
          badgeLabel: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyMatchClues,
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
          badgeLabel:
              step?.stage.label ??
              l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyLiveNow,
          headline:
              step?.title ??
              l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyFollowTheHostFor,
          body: moment.phoneAway
              ? l10n.eventSuccessEventSuccessCompanionScreenStateBodyPhoneAway
              : step?.attendeeExperience ??
                    l10n.eventSuccessEventSuccessCompanionScreenStateBodyTheHostIsPacing,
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
        badgeLabel:
            step?.stage.label ??
            l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyLivePrompt,
        headline: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyAFreshPromptJust,
        body:
            step?.attendeeExperience ??
            l10n.eventSuccessEventSuccessCompanionScreenStateBodyUseItIfThe,
        icon: CatchIcons.chat,
        choreography: choreography,
        effectKind: EventSuccessLiveEffectKind.stepChange,
      ),
      EventSuccessAttendeeMomentKind.conversationCues =>
        EventSuccessMomentPresentation(
          badgeLabel:
              step?.stage.label ??
              l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyConversationCues,
          headline: l10n
              .eventSuccessEventSuccessCompanionScreenStateVisiblecopyPickACueAnd,
          body:
              step?.attendeeExperience ??
              l10n.eventSuccessEventSuccessCompanionScreenStateBodyTheseAreLightNudges,
          icon: CatchIcons.conversations,
          choreography: choreography,
          effectKind: EventSuccessLiveEffectKind.stepChange,
        ),
      EventSuccessAttendeeMomentKind.assignment => EventSuccessMomentPresentation(
        badgeLabel: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourNextGroup,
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
        badgeLabel: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopySharedReveal,
        headline: _revealHeroHeadline(l10n, moment),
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
        badgeLabel: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyHostHelp,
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
        badgeLabel: l10n
            .eventSuccessEventSuccessCompanionScreenStateVisiblecopyAfterglow,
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
        badgeLabel: eventEnded
            ? l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyWrapped
            : attended
            ? l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyLiveNow
            : l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyBooked,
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
  AppLocalizations l10n,
  EventSuccessAttendeeMoment moment,
) => moment.assignmentModuleId == EventSuccessModuleCatalog.guidedRotations.id
    ? l10n.companionRevealNextPartner
    : l10n.companionRevealNextGroup;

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
  if (attended && eventEnded) return 'Thanks for coming';
  if (attended) return 'You’re in';
  if (showSelfCheckIn) return 'Check in when you get there';
  return 'Come back here when check-in opens';
}
