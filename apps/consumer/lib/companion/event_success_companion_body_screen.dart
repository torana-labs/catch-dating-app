part of 'event_success_companion_screen.dart';

class EventSuccessCompanionScreen extends StatefulWidget {
  const EventSuccessCompanionScreen({
    super.key,
    required this.event,
    required this.plan,
    this.spatialLayout,
    required this.userProfile,
    required this.participation,
    required this.wingmanRequestCandidates,
    this.wingmanRequest,
    this.compatibilityResponse,
    this.existingFeedback,
    this.assignment,
    this.assignmentPeerProfiles = const [],
    this.assignmentPeersLoading = false,
    this.microPodsOptedOut = false,
    this.rotationAssignment,
    this.standings,
    this.rotationPeerProfiles = const [],
    this.rotationPeersLoading = false,
    this.guidedRotationsOptedOut = false,
    this.lateArrivalResolution,
    this.arrivalMission,
    this.now,
    this.compatibilityActionState =
        const CompatibilityQuestionnaireActionState(),
    this.firstHelloActionState = const FirstHelloActionState(),
    this.selfCheckInActionState = const SelfCheckInActionState(),
    this.isSavingMicroPodsOptOut = false,
    this.isSavingGuidedRotationsOptOut = false,
    this.wingmanActionState = const WingmanRequestActionState(),
    this.feedbackActionState = const EventSuccessFeedbackActionState(),
    required this.onSaveCompatibilityAnswers,
    this.onStartArrivalMission,
    this.onCompleteArrivalMission,
    this.onSkipArrivalMission,
    this.onSetMicroPodsIncluded,
    this.onSetGuidedRotationsIncluded,
    this.onSaveWingmanRequest,
    this.onWithdrawWingmanRequest,
    this.onSubmitFeedback,
    this.onSelfCheckIn,
    this.onPlayLiveEffect,
    this.onPlayAmbientBed,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessLayout? spatialLayout;
  final UserProfile userProfile;
  final EventParticipation participation;
  final List<PublicProfile> wingmanRequestCandidates;
  final EventSuccessWingmanRequest? wingmanRequest;
  final EventSuccessCompatibilityResponse? compatibilityResponse;
  final EventSuccessFeedback? existingFeedback;
  final EventSuccessAssignment? assignment;
  final List<PublicProfile> assignmentPeerProfiles;
  final bool assignmentPeersLoading;
  final bool microPodsOptedOut;
  final EventSuccessAssignment? rotationAssignment;
  final EventSuccessStandings? standings;
  final List<PublicProfile> rotationPeerProfiles;
  final bool rotationPeersLoading;
  final bool guidedRotationsOptedOut;
  final EventSuccessLateArrivalResolution? lateArrivalResolution;
  final EventSuccessArrivalMission? arrivalMission;
  final DateTime? now;
  final CompatibilityQuestionnaireActionState compatibilityActionState;
  final FirstHelloActionState firstHelloActionState;
  final SelfCheckInActionState selfCheckInActionState;
  final bool isSavingMicroPodsOptOut;
  final bool isSavingGuidedRotationsOptOut;
  final WingmanRequestActionState wingmanActionState;
  final EventSuccessFeedbackActionState feedbackActionState;
  final Future<void> Function(List<String> answerIds)
  onSaveCompatibilityAnswers;
  final Future<void> Function()? onStartArrivalMission;
  final Future<void> Function(
    EventSuccessArrivalMission mission,
    String answerId,
  )?
  onCompleteArrivalMission;
  final VoidCallback? onSkipArrivalMission;
  final ValueChanged<bool>? onSetMicroPodsIncluded;
  final ValueChanged<bool>? onSetGuidedRotationsIncluded;
  final Future<void> Function(PublicProfile target, String note)?
  onSaveWingmanRequest;
  final Future<void> Function()? onWithdrawWingmanRequest;
  final Future<void> Function(EventSuccessFeedback feedback)? onSubmitFeedback;
  final Future<void> Function(String venueSessionToken)? onSelfCheckIn;
  final Future<void> Function(EventSuccessLiveEffectKind kind)?
  onPlayLiveEffect;
  final Future<void> Function(EventSuccessAmbientBed bed)? onPlayAmbientBed;

  @override
  State<EventSuccessCompanionScreen> createState() =>
      _EventSuccessCompanionScreenState();
}

class _EventSuccessCompanionScreenState
    extends State<EventSuccessCompanionScreen> {
  String? _lastEffectKey;

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final plan = widget.plan;
    final referenceNow = widget.now ?? DateTime.now();
    final screenState = EventSuccessCompanionScreenState.from(
      l10n: context.l10n,
      event: event,
      plan: plan,
      userProfile: widget.userProfile,
      participation: widget.participation,
      wingmanRequestCandidates: widget.wingmanRequestCandidates,
      compatibilityResponse: widget.compatibilityResponse,
      arrivalMission: widget.arrivalMission,
      arrivalMissionStartAvailable: widget.onStartArrivalMission != null,
      now: referenceNow,
    );
    final runtime = screenState.runtime;
    final attendeeMoment = screenState.attendeeMoment;
    final momentPresentation = screenState.presentation;
    final compatibilityActionState = widget.compatibilityActionState;
    final firstHelloActionState = widget.firstHelloActionState;
    final selfCheckInActionState = widget.selfCheckInActionState;
    final microPodsActionState = AssignmentOptOutActionState(
      optedOut: widget.microPodsOptedOut,
      isSaving: widget.isSavingMicroPodsOptOut,
    );
    final guidedRotationsActionState = AssignmentOptOutActionState(
      optedOut: widget.guidedRotationsOptedOut,
      isSaving: widget.isSavingGuidedRotationsOptOut,
    );
    final wingmanActionState = widget.wingmanActionState;
    final feedbackActionState = widget.feedbackActionState;
    void setMicroPodsIncluded(bool include) {
      (widget.onSetMicroPodsIncluded ?? _noopIncludeChange)(include);
    }

    void setGuidedRotationsIncluded(bool include) {
      (widget.onSetGuidedRotationsIncluded ?? _noopIncludeChange)(include);
    }

    _playMomentEffectOnce(screenState);

    final stageTheme = _CompanionStageTheme.forMoment(
      context,
      presentation: momentPresentation,
      plan: plan,
    );
    final momentContents = <Widget>[];

    void addMomentContent(Widget content, {String? momentKey}) {
      momentContents.add(
        momentKey == null
            ? content
            : CompanionStageTransitionViewport(
                momentKey: momentKey,
                child: content,
              ),
      );
    }

    final lateArrivalResolution = widget.lateArrivalResolution;
    if (lateArrivalResolution != null &&
        lateArrivalResolution.targetRoundIndex >
            plan.publishedRotationRoundIndex) {
      addMomentContent(
        CatchBanner(
          icon: CatchIcons.time,
          title: context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenTitleLateArrival,
          message: lateArrivalResolution.reason,
        ),
        momentKey: screenState.transitionKey('late-arrival'),
      );
    }

    if (attendeeMoment.showSelfCheckIn) {
      addMomentContent(
        SelfCheckInCard(
          event: event,
          actionState: selfCheckInActionState,
          onSelfCheckIn: widget.onSelfCheckIn ?? _noopVenueCheckIn,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopySelfCheckIn,
        ),
      );
    }
    if (attendeeMoment.showFirstHelloCheckIn) {
      addMomentContent(
        FirstHelloCheckInCard(
          mission: widget.arrivalMission,
          actionState: firstHelloActionState,
          onStart: widget.onStartArrivalMission,
          onComplete: widget.onCompleteArrivalMission,
          onSkip: widget.onSkipArrivalMission,
          onPlayCompleteEffect: _playCompleteGuideEffect,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyFirstHello,
        ),
      );
    }
    if (attendeeMoment.showPreCheckInPlanning) {
      addMomentContent(
        PreCheckInPlanningCard(
          microPodsEnabled: runtime.microPodsEnabled,
          guidedRotationsEnabled: runtime.guidedRotationsEnabled,
          liveRevealEnabled: runtime.liveRevealEnabled,
          socialMissionsEnabled: runtime.socialMissionsEnabled,
          wingmanRequestsEnabled: runtime.wingmanRequestsEnabled,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyPreArrival,
        ),
      );
    }
    if (attendeeMoment.showCompatibilityQuestionnaire) {
      addMomentContent(
        CompatibilityQuestionnaireSection(
          event: event,
          plan: plan,
          response: widget.compatibilityResponse,
          actionState: compatibilityActionState,
          onSaveAnswers: widget.onSaveCompatibilityAnswers,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyQuestionnaire,
        ),
      );
    }
    if (attendeeMoment.showPrompt) {
      addMomentContent(
        StagePromptCard(
          title: context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenTitleSocialPrompt,
          prompt: plan.attendeePromptFor(event),
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyPrompt,
        ),
      );
    }
    if (attendeeMoment.kind == EventSuccessAttendeeMomentKind.postEvent) {
      addMomentContent(
        PrivateAfterglowRecapCard(
          event: event,
          openersEnabled: attendeeMoment.showPostEventOpeners,
          feedbackEnabled: attendeeMoment.showFeedback,
          feedback: widget.existingFeedback,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyAfterglowRecap,
        ),
      );
    }
    if (attendeeMoment.showConversationCues) {
      final isPostEvent = attendeeMoment.showPostEventOpeners;
      addMomentContent(
        StageConversationCueCard(
          title: isPostEvent
              ? context
                    .l10n
                    .eventSuccessEventSuccessCompanionBodyScreenTitleSuggestedFirstMessageOpeners
              : context
                    .l10n
                    .eventSuccessEventSuccessCompanionBodyScreenTitleConversationCues,
          subtitle: isPostEvent
              ? context
                    .l10n
                    .eventSuccessEventSuccessCompanionBodyScreenSubtitleUseOneAfterA
              : context
                    .l10n
                    .eventSuccessEventSuccessCompanionBodyScreenSubtitlePickOneWhenThe,
          cues: isPostEvent
              ? EventSuccessConversationCueLibrary.postEventOpenersFor(
                  event,
                  l10n: context.l10n,
                )
              : EventSuccessConversationCueLibrary.liveCuesFor(
                  event: event,
                  plan: plan,
                  l10n: context.l10n,
                  activeStep: attendeeMoment.activeStep,
                ),
        ),
        momentKey: screenState.transitionKey(
          isPostEvent
              ? context
                    .l10n
                    .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyPostOpeners
              : context
                    .l10n
                    .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyLiveCues,
        ),
      );
    }
    // A live step has no card: the spotlight already carries its stage, title
    // and what the guest does.
    // `showPodAssignment` and `showRotationSchedule` are mutually exclusive
    // with `showLiveReveal` at runtime (different `EventSuccessAttendeeMoment`
    // kinds), so we render the non-reveal cards here directly and let the
    // dedicated reveal branch below handle the reveal case.
    if (attendeeMoment.showPodAssignment) {
      final assignment = widget.microPodsOptedOut ? null : widget.assignment;
      addMomentContent(
        MicroPodCard(
          assignment: assignment,
          peerProfiles: widget.assignmentPeerProfiles,
          peersLoading: widget.assignmentPeersLoading,
          actionState: microPodsActionState,
          onIncludeChanged: setMicroPodsIncluded,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyMicroPod,
        ),
      );
      if (widget.spatialLayout != null && assignment?.layoutUnitId != null) {
        addMomentContent(
          // A tile publishes the ground the map's header reads on the stage.
          CompanionStageSurface(
            child: EventSuccessRoomMap(
              layout: widget.spatialLayout!,
              assignments: [assignment!],
              viewerUid: widget.userProfile.uid,
            ),
          ),
          momentKey: screenState.transitionKey('micro-pod-room-map'),
        );
      }
    }
    if (attendeeMoment.showRotationSchedule) {
      final assignment = widget.guidedRotationsOptedOut
          ? null
          : widget.rotationAssignment;
      addMomentContent(
        RotationScheduleCard(
          assignment: assignment,
          peerProfiles: widget.rotationPeerProfiles,
          peersLoading: widget.rotationPeersLoading,
          actionState: guidedRotationsActionState,
          onIncludeChanged: setGuidedRotationsIncluded,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyRotationSchedule,
        ),
      );
      if (widget.spatialLayout != null && assignment?.layoutUnitId != null) {
        addMomentContent(
          // A tile publishes the ground the map's header reads on the stage.
          CompanionStageSurface(
            child: EventSuccessRoomMap(
              layout: widget.spatialLayout!,
              assignments: [assignment!],
              viewerUid: widget.userProfile.uid,
            ),
          ),
          momentKey: screenState.transitionKey('rotation-room-map'),
        );
      }
    }
    if (attendeeMoment.showLiveReveal && screenState.revealKind != null) {
      final isStandings =
          screenState.revealKind == EventSuccessRevealAssignmentKind.standings;
      final isRotations =
          screenState.revealKind == EventSuccessRevealAssignmentKind.rotations;
      addMomentContent(
        EventSuccessAttendeeRevealSurface(
          plan: plan,
          kind: screenState.revealKind!,
          assignment: isStandings
              ? null
              : isRotations
              ? (widget.guidedRotationsOptedOut
                    ? null
                    : widget.rotationAssignment)
              : (widget.microPodsOptedOut ? null : widget.assignment),
          standings: isStandings ? widget.standings : null,
          peerProfiles: isRotations
              ? widget.rotationPeerProfiles
              : widget.assignmentPeerProfiles,
          peersLoading: isRotations
              ? widget.rotationPeersLoading
              : widget.assignmentPeersLoading,
          optedOut: isStandings
              ? false
              : isRotations
              ? widget.guidedRotationsOptedOut
              : widget.microPodsOptedOut,
          isSavingOptOut: isRotations
              ? guidedRotationsActionState.isSaving
              : microPodsActionState.isSaving,
          onIncludeChanged: isStandings
              ? null
              : isRotations
              ? setGuidedRotationsIncluded
              : setMicroPodsIncluded,
          now: widget.now,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyLiveReveal,
        ),
      );
      final assignment = isStandings
          ? null
          : isRotations
          ? (widget.guidedRotationsOptedOut ? null : widget.rotationAssignment)
          : (widget.microPodsOptedOut ? null : widget.assignment);
      if (widget.spatialLayout != null && assignment?.layoutUnitId != null) {
        addMomentContent(
          // A tile publishes the ground the map's header reads on the stage.
          CompanionStageSurface(
            child: EventSuccessRoomMap(
              layout: widget.spatialLayout!,
              assignments: [assignment!],
              viewerUid: widget.userProfile.uid,
            ),
          ),
          momentKey: screenState.transitionKey('reveal-room-map'),
        );
      }
    }
    if (attendeeMoment.showWingmanRequest) {
      addMomentContent(
        WingmanRequestSection(
          candidates: screenState.wingmanCandidates,
          existingRequest: widget.wingmanRequest,
          actionState: wingmanActionState,
          onSaveRequest: widget.onSaveWingmanRequest ?? _noopSaveWingmanRequest,
          onWithdrawRequest: widget.onWithdrawWingmanRequest ?? _noopFuture,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyWingman,
        ),
      );
    }
    if (attendeeMoment.showFeedback) {
      addMomentContent(
        EventSuccessFeedbackForm(
          event: event,
          userProfile: widget.userProfile,
          existingFeedback: widget.existingFeedback,
          actionState: feedbackActionState,
          onSubmitFeedback: widget.onSubmitFeedback ?? _noopSubmitFeedback,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyFeedback,
        ),
      );
    }
    // The guest's matches or stage turn, for an event that runs on them. They
    // take the spotlight's place once check-in is behind the guest.
    final matches = switch (plan.progression?.kind) {
      final kind? when kind.hasContests => CompanionMatchesLiveSection(
        eventId: event.id,
        turns: !kind.hasMatches,
        now: referenceNow,
        color: _companionSpotlightColor(event),
      ),
      _ => null,
    };
    final matchesLead = matches != null && attendeeMoment.leavesRoomForMatches;
    if (matches != null) {
      if (matchesLead) {
        momentContents.insert(0, matches);
      } else {
        momentContents.add(matches);
      }
    }
    // Photos the guests here add, for the ones who checked in.
    final photos = plan.guestPhotos && screenState.attended
        ? EventPhotosLiveSection(eventId: event.id)
        : null;
    if (photos != null) momentContents.add(photos);
    if (!attendeeMoment.hasVisibleModule && matches == null && photos == null) {
      addMomentContent(
        const CompanionActionsEmptyState(),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyEmpty,
        ),
      );
    }

    if (screenState.usePaperShell) {
      return CompanionPaperScaffold(
        event: event,
        plan: plan,
        presentation: momentPresentation,
        showSelfCheckIn: attendeeMoment.showSelfCheckIn,
        eventEnded: screenState.eventEnded,
        selfCheckInActionState: selfCheckInActionState,
        onSelfCheckIn: widget.onSelfCheckIn ?? _noopVenueCheckIn,
        matches: matches,
        photos: photos,
      );
    }

    final mission = widget.arrivalMission;
    final pod = widget.microPodsOptedOut ? null : widget.assignment;
    final l10n = context.l10n;
    final lead = switch (attendeeMoment) {
      _ when attendeeMoment.showFirstHelloCheckIn && mission != null =>
        CompanionMomentLead(
          headline: l10n
              .eventSuccessEventSuccessCompanionArrivalMissionTextFindTargetdisplayname(
                targetDisplayName: mission.targetDisplayName,
              ),
          body: mission.targetContext,
          child: CatchText(
            mission.question,
            variant: CatchTextVariant.titleBar,
          ),
        ),
      _ when attendeeMoment.showPodAssignment && pod != null =>
        CompanionMomentLead(
          headline: pod.displayTitle,
          body: pod.displaySubtitle,
          child: PeopleTokenRow(
            loading: widget.assignmentPeersLoading,
            loadingLabel: l10n
                .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyLoadingGroupMembers,
            profiles: widget.assignmentPeerProfiles,
          ),
        ),
      _ => null,
    };
    return CompanionStageScaffold._(
      lead: lead,
      event: event,
      plan: plan,
      presentation: momentPresentation,
      stageTheme: stageTheme,
      showHero: !matchesLead,
      attended: screenState.attended,
      showSelfCheckIn: attendeeMoment.showSelfCheckIn,
      eventEnded: screenState.eventEnded,
      momentKey: screenState.transitionKey(
        context
            .l10n
            .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyStage,
      ),
      momentKind: attendeeMoment.kind,
      referenceNow: referenceNow,
      content: CompanionMomentPageBody(children: momentContents),
    );
  }

  Future<void> Function()? get _playCompleteGuideEffect {
    final onPlayLiveEffect = widget.onPlayLiveEffect;
    if (onPlayLiveEffect == null) return null;
    return () => onPlayLiveEffect(EventSuccessLiveEffectKind.guideComplete);
  }

  void _playMomentEffectOnce(EventSuccessCompanionScreenState screenState) {
    if (_lastEffectKey == screenState.effectKey) return;
    _lastEffectKey = screenState.effectKey;
    final effect = screenState.presentation.effectKind;
    final bed = screenState.presentation.ambientBed;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Switch the ambient bed first so the one-shot lands over the new
      // soundscape, not the previous moment's bed.
      final onPlayAmbientBed = widget.onPlayAmbientBed;
      if (onPlayAmbientBed != null) {
        unawaited(onPlayAmbientBed(bed));
      }
      if (effect != null) {
        final onPlayLiveEffect = widget.onPlayLiveEffect;
        if (onPlayLiveEffect != null) {
          unawaited(onPlayLiveEffect(effect));
        }
      }
    });
  }
}

Future<void> _noopFuture() async {}
Future<void> _noopVenueCheckIn(String _) async {}
void _noopIncludeChange(bool include) {}
Future<void> _noopSaveWingmanRequest(PublicProfile target, String note) async {}
Future<void> _noopSubmitFeedback(EventSuccessFeedback feedback) async {}
