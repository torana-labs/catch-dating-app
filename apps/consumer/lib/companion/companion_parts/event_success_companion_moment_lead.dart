part of '../event_success_companion_screen.dart';

/// What a moment is about, for its colored card: the person, the group or the
/// prompt itself, in place of a line that only announces it.
@immutable
class CompanionMomentLead {
  const CompanionMomentLead({
    required this.title,
    this.titleVariant = CatchTextVariant.displayLg,
    this.body,
    this.child,
    this.personal = false,
  });

  /// The person to find, where to look and what to ask.
  CompanionMomentLead.firstHello(
    AppLocalizations l10n,
    EventSuccessArrivalMission mission,
  ) : this(
        title: l10n
            .eventSuccessEventSuccessCompanionArrivalMissionTextFindTargetdisplayname(
              targetDisplayName: mission.targetDisplayName,
            ),
        body: mission.targetContext,
        child: CatchText(mission.question, variant: CatchTextVariant.titleBar),
        personal: true,
      );

  /// Nothing to show: the prompt was skipped.
  CompanionMomentLead.quiet(AppLocalizations l10n)
    : this(
        title: l10n.eventSuccessEventSuccessCompanionSharedTextTheHostIsRunning,
        body: l10n.eventSuccessEventSuccessCompanionSharedTextYourNextPromptOr,
      );

  /// The guest's group and its people, or the tables they move between.
  factory CompanionMomentLead.group(
    AppLocalizations l10n, {
    required Event event,
    required EventSuccessAssignment? assignment,
    required List<PublicProfile> profiles,
    required bool loading,
    required bool optedOut,
  }) {
    if (optedOut) {
      return CompanionMomentLead(
        title: l10n
            .eventSuccessEventSuccessCompanionLiveCardsTextStarterGroupsPausedFor,
        body: l10n.eventSuccessEventSuccessCompanionLiveCardsTextYouWonTBe,
      );
    }
    if (assignment == null) {
      return CompanionMomentLead(
        title: l10n
            .eventSuccessEventSuccessCompanionLiveCardsTextYourStarterGroupIs,
        body: l10n
            .eventSuccessEventSuccessCompanionLiveCardsTextTheHostWillPublish,
      );
    }
    final slots = assignment.groupRotationSlots;
    final profilesByUid = {
      for (final profile in profiles) profile.uid: profile,
    };
    return CompanionMomentLead(
      title: assignment.displayTitle,
      body: slots.isEmpty
          ? l10n.eventSuccessEventSuccessCompanionLiveCardsVisiblecopyValue1People(
              value1: assignment.peerUids.length + 1,
            )
          : assignment.displaySubtitle,
      child: slots.isEmpty || loading
          ? CompanionPeopleRow(loading: loading, profiles: profiles)
          : CatchStack(
              gap: CatchStackGap.g16,
              children: [
                for (final slot in slots)
                  CompanionScheduleRow.group(
                    event: event,
                    slot: slot,
                    profilesByUid: profilesByUid,
                  ),
              ],
            ),
      personal: true,
    );
  }

  /// The guest's rounds in order: who with, and where.
  factory CompanionMomentLead.rotations(
    AppLocalizations l10n, {
    required Event event,
    required EventSuccessAssignment? assignment,
    required List<PublicProfile> profiles,
    required bool loading,
    required bool optedOut,
  }) {
    if (optedOut) {
      return CompanionMomentLead(
        title: l10n
            .eventSuccessEventSuccessCompanionLiveCardsTextTimedRotationsPausedFor,
        body: l10n.eventSuccessEventSuccessCompanionLiveCardsTextYouWonTBe,
      );
    }
    if (assignment == null) {
      return CompanionMomentLead(
        title: l10n
            .eventSuccessEventSuccessCompanionLiveCardsTextYourRotationScheduleIs,
        body: l10n
            .eventSuccessEventSuccessCompanionLiveCardsTextYourTimedPairingsAppear,
      );
    }
    final profilesByUid = {
      for (final profile in profiles) profile.uid: profile,
    };
    return CompanionMomentLead(
      title: assignment.displayTitle,
      body: assignment.displaySubtitle,
      child: loading
          ? CatchText(
              l10n.eventSuccessEventSuccessCompanionLiveCardsLabelLoadingPartnerNames,
            )
          : CatchStack(
              gap: CatchStackGap.g16,
              children: [
                for (final entry in rotationScheduleEntries(assignment))
                  switch (entry) {
                    RotationScheduleSlot(:final slot) =>
                      CompanionScheduleRow.game(
                        event: event,
                        slot: slot,
                        profilesByUid: profilesByUid,
                        l10n: l10n,
                      ),
                    RotationScheduleBench(:final slot) =>
                      CompanionScheduleRow.bench(
                        event: event,
                        slot: slot,
                        l10n: l10n,
                      ),
                  },
              ],
            ),
    );
  }

  /// After the event: what was said about it, or the question itself.
  factory CompanionMomentLead.recap(
    AppLocalizations l10n, {
    required Event event,
    required EventSuccessFeedback? feedback,
    required bool asksFeedback,
  }) {
    if (feedback != null) {
      return CompanionMomentLead(
        title: l10n
            .eventSuccessEventSuccessCompanionFeedbackTextYourFeedbackIsSaved,
        body: l10n
            .eventSuccessEventSuccessCompanionAfterglowVisiblecopyMetnewpeoplecountPeopleRememberedWelcome(
              metNewPeopleCount: feedback.metNewPeopleCount,
              welcomeRating: feedback.welcomeRating,
            ),
        personal: true,
      );
    }
    return CompanionMomentLead(
      title: asksFeedback
          ? l10n.eventSuccessEventSuccessCompanionFeedbackTextHowDidItFeel
          : l10n.eventSuccessEventSuccessCompanionScreenStateVisiblecopyYourAfterglowIsReady,
      body: l10n
          .eventSuccessEventSuccessCompanionAfterglowVisiblecopyLongdatelabelActivitysummarylabel(
            longDateLabel: event.longDateLabel,
            activitySummaryLabel: event.activitySummaryLabel,
          ),
      personal: true,
    );
  }

  final String title;
  final CatchTextVariant titleVariant;
  final String? body;
  final Widget? child;

  /// Whether the card shows something only this guest sees, which is when the
  /// moment's privacy line belongs on it.
  final bool personal;
}
