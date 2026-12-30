part of '../event_success_repository.dart';

mixin _EventSuccessAssignmentRepository on _EventSuccessRepositoryCore {
  Future<EventSuccessAssignmentFeaturePreview> previewAssignmentFeatures({
    required String eventId,
    required List<EventSuccessAssignmentFeatureRule> rules,
    List<String> sourceFormIds = const [],
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      final result = await functions
          .httpsCallable('previewEventAssignmentFeatures')
          .call<Object?>(
            PreviewEventAssignmentFeaturesCallableRequest(
              eventId: eventId,
              rules: rules.map((rule) => rule.toJson()).toList(),
              sourceFormIds: sourceFormIds.isEmpty ? null : sourceFormIds,
            ).toJson(),
          );
      return EventSuccessAssignmentFeaturePreview.fromCallableData(result.data);
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'preview event matching coverage',
      resource: _plansPath,
    ),
  );

  Future<EventSuccessAssignmentFeatureSaveResult> configureAssignmentFeatures({
    required String eventId,
    required int expectedRevision,
    required String requestId,
    required List<EventSuccessAssignmentFeatureRule> rules,
    Map<String, List<EventSuccessTypedAnswerGroup>>? typedAnswers,
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      final result = await functions
          .httpsCallable('configureEventAssignmentFeatures')
          .call<Object?>(
            ConfigureEventAssignmentFeaturesCallableRequest(
              eventId: eventId,
              expectedRevision: expectedRevision,
              requestId: requestId,
              rules: rules.map((rule) => rule.toJson()).toList(),
              typedAnswers: typedAnswers == null
                  ? null
                  : [
                      for (final MapEntry(:key, :value) in typedAnswers.entries)
                        {
                          'featureId': key,
                          'groups': [for (final group in value) group.toJson()],
                        },
                    ],
            ).toJson(),
          );
      return EventSuccessAssignmentFeatureSaveResult.fromCallableData(
        result.data,
      );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'save event matching preferences',
      resource: _plansPath,
    ),
  );

  Stream<EventSuccessAssignment?> watchAssignmentForUser({
    required String eventId,
    required String uid,
    String moduleId = 'micro_pods',
  }) => withBackendErrorStream(
    () => _assignmentDoc(
      eventId: eventId,
      moduleId: moduleId,
      uid: uid,
    ).snapshots().map((doc) => doc.exists ? doc.data() : null),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'load your event assignment',
      resource: _assignmentsPath,
    ),
  );

  Stream<EventSuccessAssignment?> watchRotationAssignmentForUser({
    required String eventId,
    required String uid,
  }) => watchAssignmentForUser(
    eventId: eventId,
    uid: uid,
    moduleId: 'guided_rotations',
  );

  Stream<List<EventSuccessAssignment>> watchAssignmentsForEvent({
    required String eventId,
    String moduleId = 'micro_pods',
  }) => withBackendErrorStream(
    () => _assignmentsRef
        .where('eventId', isEqualTo: eventId)
        .where('moduleId', isEqualTo: moduleId)
        .limit(ReadLimitPolicy.boundedWorkingSet)
        .snapshots()
        .map((snap) => snap.docs.map((doc) => doc.data()).toList()),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'load event assignments',
      resource: _assignmentsPath,
    ),
  );

  Stream<List<EventSuccessAssignment>> watchRotationAssignmentsForEvent({
    required String eventId,
  }) =>
      watchAssignmentsForEvent(eventId: eventId, moduleId: 'guided_rotations');

  Stream<List<EventSuccessAssignmentDraft>> watchRotationDraftsForEvent({
    required String eventId,
  }) => watchDraftsForEvent(eventId: eventId, moduleId: 'guided_rotations');

  /// Groups or rounds only the event's hosts can see.
  Stream<List<EventSuccessAssignmentDraft>> watchDraftsForEvent({
    required String eventId,
    String moduleId = 'micro_pods',
  }) => withBackendErrorStream(
    () => _assignmentDraftsRef
        .where('eventId', isEqualTo: eventId)
        .where('moduleId', isEqualTo: moduleId)
        .limit(ReadLimitPolicy.boundedWorkingSet)
        .snapshots()
        .map((snap) => snap.docs.map((doc) => doc.data()).toList()),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'load prepared event groups',
      resource: _assignmentDraftsPath,
    ),
  );

  /// Makes the groups as a draft only the event's hosts can see, and says how
  /// each grouping rule turned out.
  Future<List<String>> generateMicroPodAssignments({
    required String eventId,
    required int expectedRevision,
  }) => _prepareGrouping(
    'generateEventSuccessPods',
    PrepareEventSuccessGroupsCallableRequest(
      eventId: eventId,
      expectedRevision: expectedRevision,
    ).toJson(),
    action: 'generate event pods',
  );

  /// Makes the next round as a draft only the event's hosts can see, and says
  /// how each grouping rule turned out.
  Future<List<String>> generateGuidedRotations({
    required String eventId,
    required int expectedRevision,
  }) => _prepareGrouping(
    'generateEventSuccessRotations',
    PrepareEventSuccessRotationDraftCallableRequest(
      eventId: eventId,
      expectedRevision: expectedRevision,
    ).toJson(),
    action: 'generate event rotations',
  );

  Future<List<String>> _prepareGrouping(
    String callable,
    Map<String, Object?> request, {
    required String action,
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      final result = await functions
          .httpsCallable(callable)
          .call<Object?>(request);
      return switch (result.data) {
        {'ruleResults': final List<Object?> results} => [
          for (final result in results)
            if (result case {'summary': final String summary}) summary,
        ],
        _ => const [],
      };
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: _assignmentsPath,
    ),
  );

  Future<void> overrideGuidedRotations({
    required String eventId,
    required int expectedRevision,
    required List<EventSuccessRotationOverrideRound> rounds,
  }) => withBackendErrorContext(
    () {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      return functions
          .httpsCallable('overrideEventSuccessRotations')
          .call(
            OverrideEventSuccessRotationsCallableRequest(
              eventId: eventId,
              expectedRevision: expectedRevision,
              rounds: rounds.map((round) => round.toJson()).toList(),
            ).toJson(),
          );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'adjust event rotations',
      resource: _assignmentsPath,
    ),
  );

  /// Saves hand-made groups as a draft only the event's hosts can see.
  Future<void> overrideGroupAssignments({
    required String eventId,
    required int expectedRevision,
    required List<EventSuccessGroupOverrideRound> rounds,
  }) => withBackendErrorContext(
    () {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      return functions
          .httpsCallable('overrideEventSuccessGroups')
          .call(
            OverrideEventSuccessGroupsCallableRequest(
              eventId: eventId,
              expectedRevision: expectedRevision,
              rounds: rounds.map((round) => round.toJson()).toList(),
            ).toJson(),
          );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'adjust event groups',
      resource: _assignmentsPath,
    ),
  );

  /// Shows guests the prepared groups, which have one round, or the next round
  /// of rotations. Returns the plan's new revision for the next command.
  Future<int> publishGroupingRound({
    required String eventId,
    required int expectedRevision,
    required bool confirmed,
    int roundIndex = 0,
    String moduleId = 'micro_pods',
  }) => withBackendErrorContext(
    () async {
      final functions = _functions;
      if (functions == null) {
        throw StateError('FirebaseFunctions is not configured.');
      }
      final result = await functions
          .httpsCallable('publishEventSuccessRotationRound')
          .call<Object?>(
            PublishEventSuccessRotationRoundCallableRequest(
              eventId: eventId,
              moduleId: moduleId,
              expectedRevision: expectedRevision,
              roundIndex: roundIndex,
              confirmed: confirmed,
            ).toJson(),
          );
      if (result.data case {'revision': final num revision}) {
        return revision.toInt();
      }
      throw const FormatException('Invalid published groups response.');
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'show guests their groups',
      resource: _assignmentsPath,
    ),
  );
}
