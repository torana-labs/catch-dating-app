part of '../event_success_activity_profile.dart';

EventSuccessPlaybook _playbookForFormat(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
  EventSuccessCompatibilityPolicy compatibilityPolicy,
) {
  final id = format.defaultPlaybookId;
  if (id != null) return EventSuccessPlaybookLibrary.byIdOrDefault(id);
  return switch (interactionModel) {
    EventInteractionModel.pacePods => EventSuccessPlaybookLibrary.socialRun,
    EventInteractionModel.pairedRotations =>
      EventSuccessPlaybookLibrary.pickleball,
    EventInteractionModel.teamRotations => EventSuccessPlaybookLibrary.pubQuiz,
    EventInteractionModel.seatedTable => EventSuccessPlaybookLibrary.dinner,
    EventInteractionModel.routeStops => EventSuccessPlaybookLibrary.barCrawl,
    EventInteractionModel.freeFormMixer =>
      compatibilityPolicy == EventSuccessCompatibilityPolicy.mutualInterestOnly
          ? EventSuccessPlaybookLibrary.algorithmicMixer
          : EventSuccessPlaybookLibrary.hostLedSocial,
    EventInteractionModel.hostLedProgram || EventInteractionModel.openFormat =>
      EventSuccessPlaybookLibrary.hostLedSocial,
  };
}

int _targetFor(EventSuccessPlaybook playbook) =>
    ((playbook.capacity.min + playbook.capacity.max) / 2).round();

EventSuccessDurationShape _durationShapeFor(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
) =>
    _primitiveOverride(
      format,
      'durationShape',
      EventSuccessDurationShape.values,
    ) ??
    switch (interactionModel) {
      EventInteractionModel.pacePods => EventSuccessDurationShape.segments,
      EventInteractionModel.pairedRotations ||
      EventInteractionModel.teamRotations ||
      EventInteractionModel.freeFormMixer => EventSuccessDurationShape.rounds,
      EventInteractionModel.seatedTable => EventSuccessDurationShape.courses,
      EventInteractionModel.routeStops => EventSuccessDurationShape.stops,
      EventInteractionModel.hostLedProgram ||
      EventInteractionModel.openFormat => EventSuccessDurationShape.continuous,
    };

Map<String, EventSuccessRecommendationLevel> _levelsForFormat(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
  EventSuccessCompatibilityPolicy compatibilityPolicy,
  bool assignmentSupported,
  EventSuccessUnitOutcome unitOutcome,
) {
  final base = <String, EventSuccessRecommendationLevel>{
    EventSuccessModuleCatalog.crowdBalance.id:
        EventSuccessRecommendationLevel.unsupported,
    EventSuccessModuleCatalog.checkIn.id:
        EventSuccessRecommendationLevel.unsupported,
    EventSuccessModuleCatalog.firstHelloCheckIn.id:
        EventSuccessRecommendationLevel.optional,
    EventSuccessModuleCatalog.hostScript.id:
        EventSuccessRecommendationLevel.defaultOn,
    EventSuccessModuleCatalog.microPods.id:
        EventSuccessRecommendationLevel.optional,
    EventSuccessModuleCatalog.socialMissions.id:
        EventSuccessRecommendationLevel.defaultOn,
    EventSuccessModuleCatalog.guidedRotations.id:
        EventSuccessRecommendationLevel.optional,
    EventSuccessModuleCatalog.liveReveal.id:
        EventSuccessRecommendationLevel.optional,
    EventSuccessModuleCatalog.compatibilityQuestionnaire.id:
        EventSuccessRecommendationLevel.recommended,
    EventSuccessModuleCatalog.wingmanRequests.id:
        EventSuccessRecommendationLevel.defaultOn,
    EventSuccessModuleCatalog.contextualOpeners.id:
        EventSuccessRecommendationLevel.defaultOn,
    EventSuccessModuleCatalog.decomposedFeedback.id:
        EventSuccessRecommendationLevel.defaultOn,
    EventSuccessModuleCatalog.hostAnalytics.id:
        EventSuccessRecommendationLevel.defaultOn,
    EventSuccessModuleCatalog.safetyControls.id:
        EventSuccessRecommendationLevel.unsupported,
  };

  switch (interactionModel) {
    case EventInteractionModel.pacePods:
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.unsupported;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.discouraged;
    case EventInteractionModel.pairedRotations:
      base[EventSuccessModuleCatalog.firstHelloCheckIn.id] =
          EventSuccessRecommendationLevel.recommended;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.unsupported;
    case EventInteractionModel.teamRotations:
      base[EventSuccessModuleCatalog.firstHelloCheckIn.id] =
          EventSuccessRecommendationLevel.recommended;
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.discouraged;
    case EventInteractionModel.seatedTable:
      // Tables, and their course-by-course changes, come from the group
      // assignment tool. Guided rotations are two-person pairs only.
      base[EventSuccessModuleCatalog.firstHelloCheckIn.id] =
          EventSuccessRecommendationLevel.recommended;
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.recommended;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.discouraged;
      // Phone-light by design: guests check in and see their seat once, and
      // conversation cards stay a host opt-in.
      base[EventSuccessModuleCatalog.socialMissions.id] =
          EventSuccessRecommendationLevel.recommended;
    case EventInteractionModel.routeStops:
      base[EventSuccessModuleCatalog.firstHelloCheckIn.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.unsupported;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.discouraged;
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.discouraged;
      base[EventSuccessModuleCatalog.compatibilityQuestionnaire.id] =
          EventSuccessRecommendationLevel.optional;
    case EventInteractionModel.freeFormMixer:
      base[EventSuccessModuleCatalog.firstHelloCheckIn.id] =
          EventSuccessRecommendationLevel.recommended;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.defaultOn;
      base[EventSuccessModuleCatalog.compatibilityQuestionnaire.id] =
          compatibilityPolicy ==
              EventSuccessCompatibilityPolicy.mutualInterestOnly
          ? EventSuccessRecommendationLevel.defaultOn
          : EventSuccessRecommendationLevel.recommended;
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.discouraged;
    case EventInteractionModel.hostLedProgram:
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.discouraged;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.unsupported;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.unsupported;
      base[EventSuccessModuleCatalog.compatibilityQuestionnaire.id] =
          EventSuccessRecommendationLevel.optional;
    case EventInteractionModel.openFormat:
      base[EventSuccessModuleCatalog.microPods.id] =
          EventSuccessRecommendationLevel.optional;
      base[EventSuccessModuleCatalog.guidedRotations.id] =
          EventSuccessRecommendationLevel.optional;
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.optional;
      base[EventSuccessModuleCatalog.compatibilityQuestionnaire.id] =
          EventSuccessRecommendationLevel.optional;
  }

  if (!assignmentSupported) {
    base[EventSuccessModuleCatalog.microPods.id] =
        EventSuccessRecommendationLevel.unsupported;
    base[EventSuccessModuleCatalog.guidedRotations.id] =
        EventSuccessRecommendationLevel.unsupported;
    if (unitOutcome != EventSuccessUnitOutcome.score) {
      base[EventSuccessModuleCatalog.liveReveal.id] =
          EventSuccessRecommendationLevel.unsupported;
    }
  }

  for (final moduleId in format.defaultModuleIds) {
    final level = base[moduleId];
    if (level != null && level != EventSuccessRecommendationLevel.unsupported) {
      base[moduleId] = EventSuccessRecommendationLevel.defaultOn;
    }
  }

  return base;
}

EventSuccessPhoneAvailability _phoneAvailabilityFor(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
) {
  final override = _primitiveOverride(
    format,
    'phoneAvailability',
    EventSuccessPhoneAvailability.values,
  );
  if (override != null) return override;
  return switch (interactionModel) {
    EventInteractionModel.pacePods =>
      EventSuccessPhoneAvailability.arrivalAndPostEventOnly,
    EventInteractionModel.pairedRotations ||
    EventInteractionModel.teamRotations ||
    EventInteractionModel.freeFormMixer ||
    EventInteractionModel.routeStops =>
      EventSuccessPhoneAvailability.plannedPauses,
    // Phones are at the table, but the format keeps them away by norm rather
    // than by gating dinner moments to steps.
    EventInteractionModel.seatedTable =>
      EventSuccessPhoneAvailability.continuous,
    EventInteractionModel.hostLedProgram =>
      format.activityKind.isMovementHeavy
          ? EventSuccessPhoneAvailability.hostOnlyLive
          : EventSuccessPhoneAvailability.plannedPauses,
    EventInteractionModel.openFormat =>
      EventSuccessPhoneAvailability.hostOnlyLive,
  };
}

EventSuccessRotationSuitability _rotationSuitabilityFor(
  EventFormatSnapshot format,
) {
  final override = _primitiveOverride(
    format,
    'rotationSuitability',
    EventSuccessRotationSuitability.values,
  );
  if (override != null) return override;
  final interactionModel = format.interactionModel;
  return switch (interactionModel) {
    EventInteractionModel.pacePods ||
    EventInteractionModel.routeStops ||
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => EventSuccessRotationSuitability.none,
    EventInteractionModel.pairedRotations ||
    EventInteractionModel.freeFormMixer =>
      EventSuccessRotationSuitability.continuousRounds,
    EventInteractionModel.teamRotations || EventInteractionModel.seatedTable =>
      EventSuccessRotationSuitability.plannedBreaks,
  };
}

EventSuccessAssignmentAlgorithm _assignmentAlgorithmFor(
  EventFormatSnapshot format,
) {
  final override = _primitiveOverride(
    format,
    'assignmentAlgorithm',
    EventSuccessAssignmentAlgorithm.values,
  );
  if (override != null) return override;
  final interactionModel = format.interactionModel;
  return switch (interactionModel) {
    EventInteractionModel.pacePods => EventSuccessAssignmentAlgorithm.pacePods,
    EventInteractionModel.pairedRotations =>
      EventSuccessAssignmentAlgorithm.pairRotations,
    EventInteractionModel.teamRotations =>
      EventSuccessAssignmentAlgorithm.teamBalancer,
    EventInteractionModel.seatedTable =>
      EventSuccessAssignmentAlgorithm.tableSeating,
    EventInteractionModel.freeFormMixer =>
      EventSuccessAssignmentAlgorithm.socialPods,
    EventInteractionModel.routeStops ||
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => EventSuccessAssignmentAlgorithm.none,
  };
}

EventSuccessCompatibilityPolicy _compatibilityPolicyFor(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
) {
  final override = _primitiveOverride(
    format,
    'compatibilityPolicy',
    EventSuccessCompatibilityPolicy.values,
  );
  if (override != null) return override;
  return switch (interactionModel) {
    EventInteractionModel.freeFormMixer =>
      format.activityKind == ActivityKind.singlesMixer
          ? EventSuccessCompatibilityPolicy.mutualInterestOnly
          : EventSuccessCompatibilityPolicy.questionnaireClueOnly,
    EventInteractionModel.teamRotations ||
    EventInteractionModel.seatedTable ||
    EventInteractionModel.pairedRotations ||
    EventInteractionModel.routeStops =>
      EventSuccessCompatibilityPolicy.questionnaireClueOnly,
    EventInteractionModel.pacePods =>
      EventSuccessCompatibilityPolicy.socialCohortBalance,
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => EventSuccessCompatibilityPolicy.none,
  };
}

EventSuccessMatchingObjective _matchingObjectiveFor(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
  EventSuccessCompatibilityPolicy compatibilityPolicy,
) {
  final override = _primitiveOverride(
    format,
    'matchingObjective',
    EventSuccessMatchingObjective.values,
  );
  if (override != null) return override;
  return switch (interactionModel) {
    EventInteractionModel.pacePods => EventSuccessMatchingObjective.affinity,
    EventInteractionModel.pairedRotations =>
      EventSuccessMatchingObjective.balance,
    EventInteractionModel.teamRotations => EventSuccessMatchingObjective.spread,
    EventInteractionModel.seatedTable => EventSuccessMatchingObjective.affinity,
    EventInteractionModel.freeFormMixer =>
      compatibilityPolicy == EventSuccessCompatibilityPolicy.mutualInterestOnly
          ? EventSuccessMatchingObjective.romantic
          : EventSuccessMatchingObjective.coverage,
    EventInteractionModel.routeStops ||
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => EventSuccessMatchingObjective.coverage,
  };
}

EventSuccessUnitOutcome _unitOutcomeFor(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
) {
  final override = _primitiveOverride(
    format,
    'unitOutcome',
    EventSuccessUnitOutcome.values,
  );
  if (override != null) return override;
  return switch (interactionModel) {
    EventInteractionModel.pacePods => EventSuccessUnitOutcome.completion,
    // Teams add up points by team; court games add them up by player, since
    // partners change every round.
    EventInteractionModel.teamRotations ||
    EventInteractionModel.pairedRotations => EventSuccessUnitOutcome.score,
    EventInteractionModel.seatedTable ||
    EventInteractionModel.freeFormMixer ||
    EventInteractionModel.routeStops ||
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => EventSuccessUnitOutcome.none,
  };
}

EventSuccessAccountability _accountabilityFor(
  EventFormatSnapshot format,
  EventInteractionModel interactionModel,
) {
  final override = _primitiveOverride(
    format,
    'accountability',
    EventSuccessAccountability.values,
  );
  if (override != null) return override;
  return switch (interactionModel) {
    EventInteractionModel.pacePods ||
    EventInteractionModel.routeStops => EventSuccessAccountability.sweep,
    EventInteractionModel.pairedRotations ||
    EventInteractionModel.teamRotations ||
    EventInteractionModel.seatedTable ||
    EventInteractionModel.freeFormMixer ||
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => EventSuccessAccountability.none,
  };
}

EventInteractionModel _effectiveInteractionModel(
  EventInteractionModel interactionModel,
  EventSuccessAssignmentAlgorithm assignmentAlgorithm,
) {
  final mapped = switch (assignmentAlgorithm) {
    EventSuccessAssignmentAlgorithm.pacePods => EventInteractionModel.pacePods,
    EventSuccessAssignmentAlgorithm.pairRotations =>
      EventInteractionModel.pairedRotations,
    EventSuccessAssignmentAlgorithm.teamBalancer =>
      EventInteractionModel.teamRotations,
    EventSuccessAssignmentAlgorithm.tableSeating =>
      EventInteractionModel.seatedTable,
    EventSuccessAssignmentAlgorithm.socialPods =>
      EventInteractionModel.freeFormMixer,
    EventSuccessAssignmentAlgorithm.none => null,
  };
  return mapped ?? interactionModel;
}

T? _primitiveOverride<T extends Enum>(
  EventFormatSnapshot format,
  String key,
  List<T> values,
) {
  final raw = format.eventSuccessPrimitives[key];
  if (raw is! String) return null;
  final normalized = raw.trim();
  for (final value in values) {
    if (value.name == normalized) return value;
  }
  return null;
}

/// What a tool a host can switch on does for guests, in one sentence. The
/// tools no host switches have none.
Map<String, String> _reasonsFor(EventInteractionModel interactionModel) => {
  EventSuccessModuleCatalog.firstHelloCheckIn.id:
      'Each guest meets one person as they check in.',
  EventSuccessModuleCatalog.hostScript.id:
      'A few lines to read out once everyone is there.',
  EventSuccessModuleCatalog.socialMissions.id:
      'Small ideas for starting a conversation.',
  EventSuccessModuleCatalog.microPods.id: 'Guests start in small groups.',
  EventSuccessModuleCatalog.guidedRotations.id:
      'Guests change partners at set times.',
  EventSuccessModuleCatalog.liveReveal.id:
      'A countdown, then everyone sees their partner or group at once.',
  ...switch (interactionModel) {
    EventInteractionModel.pacePods => {
      EventSuccessModuleCatalog.microPods.id: 'Guests start in groups by pace.',
    },
    EventInteractionModel.pairedRotations => {
      EventSuccessModuleCatalog.guidedRotations.id:
          'Guests change courts and partners each round.',
    },
    EventInteractionModel.teamRotations => {
      EventSuccessModuleCatalog.microPods.id: 'Guests are put into teams.',
      EventSuccessModuleCatalog.liveReveal.id:
          'A countdown, then everyone sees their team at once.',
    },
    EventInteractionModel.seatedTable => {
      EventSuccessModuleCatalog.guidedRotations.id:
          'Guests change tables at set times, such as between courses.',
      EventSuccessModuleCatalog.liveReveal.id:
          'A countdown, then everyone sees their table at once.',
      EventSuccessModuleCatalog.socialMissions.id:
          'Off to start with, so phones stay away at the table. Turn it on for cards with things to talk about.',
    },
    EventInteractionModel.routeStops => {
      EventSuccessModuleCatalog.firstHelloCheckIn.id:
          'Guests meet one person and check each other in, so the group mixes before the first stop.',
    },
    EventInteractionModel.freeFormMixer ||
    EventInteractionModel.hostLedProgram ||
    EventInteractionModel.openFormat => const <String, String>{},
  },
};
