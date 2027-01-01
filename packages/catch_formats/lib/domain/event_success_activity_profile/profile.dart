part of '../event_success_activity_profile.dart';

class EventSuccessActivityProfile {
  const EventSuccessActivityProfile({
    required this.activityKind,
    required this.formatLabel,
    required this.interactionModel,
    required this.playbook,
    required this.durationShape,
    required this.structureConfig,
    required this.phoneAvailability,
    required this.rotationSuitability,
    required this.assignmentAlgorithm,
    required this.compatibilityPolicy,
    required this.matchingObjective,
    required this.unitOutcome,
    required this.accountability,
    required this.assignmentSupported,
    required this.recommendations,
    this.compatibilityAffectsRankingByDefault = false,
  });

  factory EventSuccessActivityProfile.forActivity(
    ActivityKind activityKind, {
    int? targetAttendeeCount,
  }) => EventSuccessActivityProfile.forFormat(
    EventFormatSnapshot.fromActivityKind(activityKind),
    targetAttendeeCount: targetAttendeeCount,
  );

  factory EventSuccessActivityProfile.forFormat(
    EventFormatSnapshot format, {
    int? targetAttendeeCount,
  }) {
    final assignmentAlgorithm = _assignmentAlgorithmFor(format);
    final interactionModel = _effectiveInteractionModel(
      format.interactionModel,
      assignmentAlgorithm,
    );
    final compatibilityPolicy = _compatibilityPolicyFor(
      format,
      interactionModel,
    );
    final matchingObjective = _matchingObjectiveFor(
      format,
      interactionModel,
      compatibilityPolicy,
    );
    final unitOutcome = _unitOutcomeFor(format, interactionModel);
    final accountability = _accountabilityFor(format, interactionModel);
    final assignmentSupported =
        assignmentAlgorithm != EventSuccessAssignmentAlgorithm.none;
    final playbook = _playbookForFormat(
      format,
      interactionModel,
      compatibilityPolicy,
    );
    final durationShape = _durationShapeFor(format, interactionModel);
    final structureConfig =
        EventSuccessStructureConfig.defaultForInteractionModel(
          interactionModel,
          targetAttendeeCount: targetAttendeeCount ?? _targetFor(playbook),
        );
    final levels = _levelsForFormat(
      format,
      interactionModel,
      compatibilityPolicy,
      assignmentSupported,
      unitOutcome,
    );
    final reasons = _reasonsFor(interactionModel);
    final phoneAvailability = _phoneAvailabilityFor(format, interactionModel);
    final phoneNote = eventSuccessPhoneAvailabilityNote(
      phoneAvailability,
      durationShape,
    );
    final recommendations = <EventSuccessModuleRecommendation>[
      for (final module in playbook.modules)
        EventSuccessModuleRecommendation(
          module: module,
          level: levels[module.id] ?? EventSuccessRecommendationLevel.optional,
          reason: [
            reasons[module.id] ?? module.hostPromise,
            if (_guestPhoneModuleIds.contains(module.id)) ?phoneNote,
          ].join(' '),
        ),
    ];

    return EventSuccessActivityProfile(
      activityKind: format.activityKind,
      formatLabel: format.label,
      interactionModel: interactionModel,
      playbook: playbook,
      durationShape: durationShape,
      structureConfig: structureConfig,
      phoneAvailability: phoneAvailability,
      rotationSuitability: _rotationSuitabilityFor(format),
      assignmentAlgorithm: assignmentAlgorithm,
      compatibilityPolicy: compatibilityPolicy,
      matchingObjective: matchingObjective,
      unitOutcome: unitOutcome,
      accountability: accountability,
      assignmentSupported: assignmentSupported,
      recommendations: recommendations,
      compatibilityAffectsRankingByDefault:
          compatibilityPolicy ==
          EventSuccessCompatibilityPolicy.mutualInterestOnly,
    );
  }

  final ActivityKind activityKind;
  final String formatLabel;
  final EventInteractionModel interactionModel;
  final EventSuccessPlaybook playbook;
  final EventSuccessDurationShape durationShape;
  final EventSuccessStructureConfig structureConfig;
  final EventSuccessPhoneAvailability phoneAvailability;
  final EventSuccessRotationSuitability rotationSuitability;
  final EventSuccessAssignmentAlgorithm assignmentAlgorithm;
  final EventSuccessCompatibilityPolicy compatibilityPolicy;
  final EventSuccessMatchingObjective matchingObjective;
  final EventSuccessUnitOutcome unitOutcome;
  final EventSuccessAccountability accountability;

  /// Whether groups can be made for guests; only a format without groups has
  /// nothing to make.
  final bool assignmentSupported;

  /// Whether a live reveal can show score or rank standings without an
  /// assignment. The runtime and host live surface use the same rule.
  bool get revealShowsStandings =>
      unitOutcome == EventSuccessUnitOutcome.score ||
      (unitOutcome == EventSuccessUnitOutcome.rank && assignmentSupported);
  final List<EventSuccessModuleRecommendation> recommendations;
  final bool compatibilityAffectsRankingByDefault;

  String get defaultAttendeePrompt {
    return switch (interactionModel) {
      EventInteractionModel.pacePods =>
        StructuredDomainCopy.eventSuccessPromptPacePods,
      EventInteractionModel.pairedRotations =>
        StructuredDomainCopy.eventSuccessPromptPairedRotations,
      EventInteractionModel.teamRotations =>
        StructuredDomainCopy.eventSuccessPromptTeamRotations,
      EventInteractionModel.seatedTable =>
        StructuredDomainCopy.eventSuccessPromptSeatedTable,
      EventInteractionModel.freeFormMixer =>
        StructuredDomainCopy.eventSuccessPromptFreeFormMixer,
      EventInteractionModel.routeStops =>
        StructuredDomainCopy.eventSuccessPromptRouteStops,
      EventInteractionModel.hostLedProgram ||
      EventInteractionModel.openFormat =>
        StructuredDomainCopy.eventSuccessPromptOpenFormat,
    };
  }

  Set<String> get defaultModuleIds => recommendations
      .where((recommendation) => recommendation.selectedByDefault)
      .map((recommendation) => recommendation.module.id)
      .toSet();

  Set<String> get selectableModuleIds => recommendations
      .where((recommendation) => recommendation.selectable)
      .map((recommendation) => recommendation.module.id)
      .toSet();

  bool isSelectable(String moduleId) => selectableModuleIds.contains(moduleId);
}
