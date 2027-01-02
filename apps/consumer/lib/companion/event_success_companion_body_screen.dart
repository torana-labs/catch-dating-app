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
    this.wingmanCandidatesLoading = false,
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
    this.microPodsOptOutError,
    this.isSavingGuidedRotationsOptOut = false,
    this.guidedRotationsOptOutError,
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
  final bool wingmanCandidatesLoading;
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
  final Object? microPodsOptOutError;
  final bool isSavingGuidedRotationsOptOut;
  final Object? guidedRotationsOptOutError;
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

  /// The moment whose prompt or cues the guest put away. The next step offers
  /// its own again.
  String? _skippedMomentKey;

  EventSuccessAssignment? get _microPodAssignment =>
      widget.microPodsOptedOut ? null : widget.assignment;

  EventSuccessAssignment? get _rotationAssignment =>
      widget.guidedRotationsOptedOut ? null : widget.rotationAssignment;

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
    final attendeeMoment = screenState.attendeeMoment;
    final momentPresentation = screenState.presentation;
    final compatibilityActionState = widget.compatibilityActionState;
    final firstHelloActionState = widget.firstHelloActionState;
    final selfCheckInActionState = widget.selfCheckInActionState;
    final wingmanActionState = widget.wingmanActionState;
    final feedbackActionState = widget.feedbackActionState;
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
        CatchNotice.inline(
          icon: CatchIcons.time,
          title: context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenTitleLateArrival,
          body: lateArrivalResolution.reason,
        ),
        momentKey: screenState.transitionKey('late-arrival'),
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
    if (attendeeMoment.showCompatibilityQuestionnaire) {
      addMomentContent(
        CompatibilityQuestionnaireSection(
          color: _companionSpotlightColor(event),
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
    final skippable =
        attendeeMoment.showPrompt ||
        attendeeMoment.kind == EventSuccessAttendeeMomentKind.conversationCues;
    if (skippable && _skippedMomentKey != screenState.effectKey) {
      addMomentContent(
        CompanionStageSurface(
          child: CompanionPromptSkipRow(
            onSkip: () =>
                setState(() => _skippedMomentKey = screenState.effectKey),
          ),
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyPrompt,
        ),
      );
    }
    // A live step has no card: the spotlight already carries its stage, title
    // and what the guest does.
    void addIncludeMe({required bool rotations}) => addMomentContent(
      rotations
          ? IncludeMeField(
              label: context
                  .l10n
                  .eventSuccessEventSuccessCompanionLiveCardsLabelIncludeMeInTimed,
              included: !widget.guidedRotationsOptedOut,
              busy: widget.isSavingGuidedRotationsOptOut,
              error: widget.guidedRotationsOptOutError,
              onChanged:
                  widget.onSetGuidedRotationsIncluded ?? _noopIncludeChange,
            )
          : IncludeMeField(
              label: context
                  .l10n
                  .eventSuccessEventSuccessCompanionLiveCardsLabelIncludeMeInStarter,
              included: !widget.microPodsOptedOut,
              busy: widget.isSavingMicroPodsOptOut,
              error: widget.microPodsOptOutError,
              onChanged: widget.onSetMicroPodsIncluded ?? _noopIncludeChange,
            ),
      momentKey: screenState.transitionKey(
        rotations
            ? context
                  .l10n
                  .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyRotationSchedule
            : context
                  .l10n
                  .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyMicroPod,
      ),
    );

    void addRoomMap(EventSuccessAssignment? assignment, String key) {
      final layout = widget.spatialLayout;
      if (layout == null || assignment?.layoutUnitId == null) return;
      addMomentContent(
        CatchSection(
          title: context.l10n.eventSuccessRoomMapTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            EventSuccessRoomMap(
              layout: layout,
              assignments: [assignment!],
              activityKind: event.activityKind,
              viewerUid: widget.userProfile.uid,
              showHeader: false,
            ),
          ],
        ),
        momentKey: screenState.transitionKey(key),
      );
    }

    // `showPodAssignment` and `showRotationSchedule` are mutually exclusive
    // with `showLiveReveal` at runtime (different `EventSuccessAttendeeMoment`
    // kinds). Their group or schedule is on the colored card, so only what the
    // guest can change and the room come below it.
    if (attendeeMoment.showPodAssignment) {
      addRoomMap(_microPodAssignment, 'micro-pod-room-map');
      addIncludeMe(rotations: false);
    }
    if (attendeeMoment.showRotationSchedule) {
      addRoomMap(_rotationAssignment, 'rotation-room-map');
      addIncludeMe(rotations: true);
    }
    final revealKind = screenState.revealKind;
    if (attendeeMoment.showLiveReveal && revealKind != null) {
      final rotations =
          revealKind == EventSuccessRevealAssignmentKind.rotations;
      final standings =
          revealKind == EventSuccessRevealAssignmentKind.standings;
      final assignment = standings
          ? null
          : rotations
          ? _rotationAssignment
          : _microPodAssignment;
      addMomentContent(
        EventSuccessAttendeeRevealSurface(
          event: event,
          plan: plan,
          kind: revealKind,
          color: _companionSpotlightColor(event),
          assignment: assignment,
          standings: standings ? widget.standings : null,
          peerProfiles: rotations
              ? widget.rotationPeerProfiles
              : widget.assignmentPeerProfiles,
          peersLoading: rotations
              ? widget.rotationPeersLoading
              : widget.assignmentPeersLoading,
          optedOut: rotations
              ? widget.guidedRotationsOptedOut
              : !standings && widget.microPodsOptedOut,
          now: widget.now,
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyLiveReveal,
        ),
      );
      addRoomMap(assignment, 'reveal-room-map');
      if (!standings) addIncludeMe(rotations: rotations);
    }
    if (attendeeMoment.showWingmanRequest) {
      addMomentContent(
        WingmanRequestSection(
          candidates: screenState.wingmanCandidates,
          loading: widget.wingmanCandidatesLoading,
          othersHere: widget.wingmanRequestCandidates.isNotEmpty,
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
    if (attendeeMoment.showPostEventOpeners) {
      addMomentContent(
        StageConversationCueCard(
          title: context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenTitleSuggestedFirstMessageOpeners,
          subtitle: context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenSubtitleUseOneAfterA,
          cues: EventSuccessConversationCueLibrary.postEventOpenersFor(
            event,
            l10n: context.l10n,
          ),
        ),
        momentKey: screenState.transitionKey(
          context
              .l10n
              .eventSuccessEventSuccessCompanionBodyScreenVisiblecopyPostOpeners,
        ),
      );
    }
    // Who the guest plays with stays on the page through the steps that are
    // about something else.
    if (screenState.attended &&
        screenState.runtime.keepsAssignmentInView &&
        !attendeeMoment.showPodAssignment &&
        !attendeeMoment.showRotationSchedule) {
      final rotations = _rotationAssignment != null;
      final assignment = _rotationAssignment ?? _microPodAssignment;
      if (assignment != null) {
        final lead = _assignmentLead(rotations: rotations);
        addMomentContent(
          CatchSection(
            key: const ValueKey<String>('companion-assignment'),
            title: lead.title,
            note: lead.body,
            dividers: CatchSectionPlacement.none,
            children: [?lead.child],
          ),
        );
        addRoomMap(assignment, 'assignment-room-map');
      }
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

    return CompanionStageScaffold._(
      lead: _leadFor(screenState),
      event: event,
      plan: plan,
      presentation: momentPresentation,
      stageTheme: stageTheme,
      // The reveal and the questions draw the colored card themselves: the
      // countdown runs in it, and the question on it changes.
      showHero:
          !matchesLead &&
          !attendeeMoment.showLiveReveal &&
          !attendeeMoment.showCompatibilityQuestionnaire,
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

  /// The guest's own partners and rounds, or their group.
  CompanionMomentLead _assignmentLead({required bool rotations}) => rotations
      ? CompanionMomentLead.rotations(
          context.l10n,
          event: widget.event,
          assignment: widget.rotationAssignment,
          profiles: widget.rotationPeerProfiles,
          loading: widget.rotationPeersLoading,
          optedOut: widget.guidedRotationsOptedOut,
          now: widget.now ?? DateTime.now(),
        )
      : CompanionMomentLead.group(
          context.l10n,
          event: widget.event,
          assignment: widget.assignment,
          profiles: widget.assignmentPeerProfiles,
          loading: widget.assignmentPeersLoading,
          optedOut: widget.microPodsOptedOut,
          now: widget.now ?? DateTime.now(),
        );

  /// What the colored card holds, for the moments that have a thing to show.
  CompanionMomentLead? _leadFor(EventSuccessCompanionScreenState screenState) {
    final l10n = context.l10n;
    final event = widget.event;
    final moment = screenState.attendeeMoment;
    final skipped = _skippedMomentKey == screenState.effectKey;
    switch (moment.kind) {
      case EventSuccessAttendeeMomentKind.firstHelloCheckIn:
        final mission = widget.arrivalMission;
        return mission == null
            ? null
            : CompanionMomentLead.firstHello(l10n, mission);
      case EventSuccessAttendeeMomentKind.socialPrompt:
        return skipped
            ? CompanionMomentLead.quiet(l10n)
            : CompanionMomentLead(
                title: widget.plan.attendeePromptFor(event),
                titleVariant: CatchTextVariant.displaySm,
              );
      case EventSuccessAttendeeMomentKind.conversationCues:
        if (skipped) return CompanionMomentLead.quiet(l10n);
        // Without the step: what it is for is the host's plan, not a line to say.
        final cues = EventSuccessConversationCueLibrary.liveCuesFor(
          event: event,
          plan: widget.plan,
          l10n: l10n,
        );
        return CompanionMomentLead(
          title: screenState.presentation.headline,
          child: CatchStack(
            children: [for (final cue in cues.take(3)) StageCueCard(cue: cue)],
          ),
        );
      case EventSuccessAttendeeMomentKind.assignment:
        return _assignmentLead(rotations: !moment.showPodAssignment);
      case EventSuccessAttendeeMomentKind.wingmanRequest:
        final request = widget.wingmanRequest;
        if (request == null || !request.isActive) return null;
        final target = widget.wingmanRequestCandidates
            .where((profile) => profile.uid == request.targetUid)
            .firstOrNull;
        return CompanionMomentLead(
          title: l10n
              .eventSuccessEventSuccessCompanionWingmanTextRequestSentForValue1(
                value1:
                    target?.name ??
                    l10n.eventSuccessEventSuccessCompanionWingmanTextThisAttendee,
              ),
          personal: true,
        );
      case EventSuccessAttendeeMomentKind.postEvent:
        return CompanionMomentLead.recap(
          l10n,
          event: event,
          feedback: widget.existingFeedback,
          asksFeedback: moment.showFeedback,
        );
      case EventSuccessAttendeeMomentKind.none
          when widget.compatibilityResponse != null && !screenState.attended:
        return CompanionMomentLead(
          title: l10n.companionAnswersSaved,
          body: l10n.companionAnswersSavedBody,
        );
      case _:
        return null;
    }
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
