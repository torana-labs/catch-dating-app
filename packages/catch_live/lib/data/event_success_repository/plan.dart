part of '../event_success_repository.dart';

mixin _EventSuccessPlanRepository on _EventSuccessRepositoryCore {
  Stream<EventSuccessPlan?> watchPlan(String eventId) => withBackendErrorStream(
    () => _planRef(
      eventId,
    ).snapshots().map((doc) => doc.exists ? doc.data() : null),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'open live event guide',
      resource: _plansPath,
    ),
  );

  Future<EventSuccessPlan?> fetchPlan(String eventId) =>
      withBackendErrorContext(
        () async {
          final doc = await _planRef(eventId).get();
          return doc.exists ? doc.data() : null;
        },
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'open live event guide',
          resource: _plansPath,
        ),
      );

  /// Saves the plan's setup fields through `saveEventSuccessPlanSetup`,
  /// fenced on the plan's [expectedUpdatedAt]. The server refuses once the
  /// event has started or has guests, or the plan is locked, and when the
  /// plan changed on another device since it was read.
  Future<void> savePlan(
    EventSuccessPlan plan, {
    required DateTime expectedUpdatedAt,
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      await functions
          .httpsCallable('saveEventSuccessPlanSetup')
          .call<Object?>(
            SaveEventSuccessPlanSetupCallableRequest(
              eventId: plan.eventId,
              expectedUpdatedAtMicros: expectedUpdatedAt.microsecondsSinceEpoch,
              setup: eventSuccessPlanSetupFields(plan),
            ).toJson(),
          );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'save live event guide',
      resource: _plansPath,
    ),
  );

  /// Saves what the event tells its guests by itself and whether they can add
  /// photos. Unlike [savePlan] this works after guests have booked.
  Future<void> saveGuestOptions({
    required String eventId,
    required Set<EventRunMessage> messages,
    required bool guestPhotos,
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      await functions
          .httpsCallable('saveEventGuestOptions')
          .call<Object?>(
            SaveEventGuestOptionsCallableRequest(
              eventId: eventId,
              messages: EventRunMessage.toJson(messages),
              guestPhotos: guestPhotos,
            ).toJson(),
          );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'save what guests get',
      resource: _plansPath,
    ),
  );

  /// Adds, edits, removes or reorders one run-of-show step through
  /// `saveEventPlanStep`, fenced on the plan's live-control revision. The
  /// first edit of a plan still on its playbook sends [baseSteps], the
  /// steps the host is looking at. A retry with the same [requestId]
  /// replays.
  Future<void> saveEventPlanStep({
    required String eventId,
    required String requestId,
    required int expectedLiveControlRevision,
    required EventSuccessPlanStepOp op,
    EventSuccessPlanStep? step,
    String? stepId,
    int? atIndex,
    List<String>? orderedStepIds,
    List<EventSuccessPlanStep>? baseSteps,
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      await functions
          .httpsCallable('saveEventPlanStep')
          .call<Object?>(
            SaveEventPlanStepCallableRequest(
              eventId: eventId,
              requestId: requestId,
              expectedLiveControlRevision: expectedLiveControlRevision,
              op: op.name,
              step: step?.toCommandJson(),
              stepId: stepId,
              atIndex: atIndex,
              orderedStepIds: orderedStepIds,
              baseSteps: baseSteps
                  ?.map((step) => step.toCommandJson())
                  .toList(growable: false),
            ).toJson(),
          );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'save run of show step',
      resource: _plansPath,
    ),
  );

  /// Changes one crawl stop on the night and, with a [message], tells
  /// everyone booked, through `changeEventCrawlStop`, fenced on the plan's
  /// live-control revision. A retry with the same [requestId] replays both.
  Future<void> changeEventCrawlStop({
    required String eventId,
    required String requestId,
    required int expectedLiveControlRevision,
    required String stopId,
    required String title,
    required String? address,
    required String? message,
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      await functions
          .httpsCallable('changeEventCrawlStop')
          .call<Object?>(
            ChangeEventCrawlStopCallableRequest(
              eventId: eventId,
              requestId: requestId,
              expectedLiveControlRevision: expectedLiveControlRevision,
              stopId: stopId,
              stop: {'title': title, 'address': address},
              message: message,
            ).toJson(),
          );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'change crawl stop',
      resource: _plansPath,
    ),
  );

  /// Moves the run of show to [activeStepIndex]. [activeStepIsActivity]
  /// says whether the new step is the core activity; false (a planned stop)
  /// lets guest cues the phone rule held back go out.
  Future<void> updateActiveStep({
    required String eventId,
    required int activeStepIndex,
    required int expectedRevision,
    bool? activeStepIsActivity,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'setActiveStep',
        activeStepIndex: activeStepIndex,
        activeStepIsActivity: activeStepIsActivity,
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'update live event step',
      resource: _plansPath,
    ),
  );

  /// Freezes the active step's clock. Pausing a paused step replays.
  Future<void> pauseActiveStep({
    required String eventId,
    required int expectedRevision,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'pauseActiveStep',
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'pause live event step',
      resource: _plansPath,
    ),
  );

  /// Restarts the active step's clock where it stopped. Resuming a running
  /// step replays.
  Future<void> resumeActiveStep({
    required String eventId,
    required int expectedRevision,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'resumeActiveStep',
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'resume live event step',
      resource: _plansPath,
    ),
  );

  Future<void> startLiveRevealCountdown({
    required String eventId,
    required int roundIndex,
    required int expectedRevision,
    required bool confirmed,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'startRevealCountdown',
        roundIndex: roundIndex,
        confirmed: confirmed,
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'start reveal countdown',
      resource: _plansPath,
    ),
  );

  Future<void> revealLiveRound({
    required String eventId,
    required int roundIndex,
    required int expectedRevision,
    required bool confirmed,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'publishReveal',
        roundIndex: roundIndex,
        confirmed: confirmed,
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'reveal event round',
      resource: _plansPath,
    ),
  );

  Future<void> cancelLiveRevealCountdown({
    required String eventId,
    required int expectedRevision,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'cancelRevealCountdown',
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'cancel event reveal countdown',
      resource: _plansPath,
    ),
  );

  Future<void> completePlan({
    required String eventId,
    required int expectedRevision,
    required bool accountabilityAcknowledged,
  }) => withBackendErrorContext(
    () => _callLiveAction(
      EventSuccessLiveActionCallableRequest(
        eventId: eventId,
        expectedRevision: expectedRevision,
        action: 'complete',
        accountabilityAcknowledged: accountabilityAcknowledged,
      ),
    ),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'complete live event guide',
      resource: _plansPath,
    ),
  );

  Future<void> _callLiveAction(
    EventSuccessLiveActionCallableRequest request,
  ) async {
    final functions = _functions;
    if (functions == null) {
      throw StateError('FirebaseFunctions is not configured.');
    }
    await functions
        .httpsCallable('controlEventSuccessLive')
        .call(request.toJson());
  }
}

/// The setup fields `saveEventSuccessPlanSetup` writes: the same set, in the
/// same shapes, the plan screen wrote to the plan directly before.
Map<String, Object?> eventSuccessPlanSetupFields(EventSuccessPlan plan) => {
  'playbookId': plan.playbookId,
  'selectedModuleIds': plan.selectedModuleIds,
  'targetAttendeeCount': plan.targetAttendeeCount,
  'structureConfig': plan.structureConfig.toJson(),
  'entry': (plan.entry ?? const EventEntrySettings.person()).toJson(),
  'progression': ?plan.progression?.toJson(),
  'result': ?plan.result?.toJson(),
  'messages': EventRunMessage.toJson(plan.messages),
  'guestPhotos': plan.guestPhotos,
  'hostGoal': plan.hostGoal,
  'wingmanRequestsEnabled': plan.wingmanRequestsEnabled,
  'contextualOpenersEnabled': plan.contextualOpenersEnabled,
  'compatibilityAffectsRanking': plan.compatibilityAffectsRanking,
  'questionnaireConfig': plan.questionnaireConfig.toJson(),
  'conversationGraphConsentMode': plan.conversationGraphConsentMode.name,
  'attendeePrompt': plan.attendeePrompt,
};
