import 'package:catch_formats/domain/event_entry_settings.dart';
import 'package:catch_formats/domain/event_run_settings.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/structured_domain_copy.g.dart';

enum EventSuccessConversationGraphConsentMode { optIn, optOut }

class EventSuccessHostDraft {
  const EventSuccessHostDraft({
    required this.playbook,
    required this.selectedModuleIds,
    required this.targetAttendeeCount,
    required this.structureConfig,
    this.hostGoal = StructuredDomainCopy.eventSuccessDefaultHostGoal,
    this.wingmanRequestsEnabled = true,
    this.contextualOpenersEnabled = true,
    this.compatibilityAffectsRanking = false,
    this.questionnaireConfig =
        const EventSuccessQuestionnaireConfig.defaultTemplate(),
    this.conversationGraphConsentMode =
        EventSuccessConversationGraphConsentMode.optIn,
    this.signUpTogether = false,
    this.progression,
    this.result,
    this.revealShowsStandings = false,
  }) : assert(targetAttendeeCount > 0);

  factory EventSuccessHostDraft.fromPlaybook(
    EventSuccessPlaybook playbook, {
    int? targetAttendeeCount,
  }) {
    final target =
        targetAttendeeCount ??
        ((playbook.capacity.min + playbook.capacity.max) / 2).round();
    final profile = EventSuccessActivityProfile.forActivity(
      playbook.activityType,
      targetAttendeeCount: target,
    );
    return EventSuccessHostDraft(
      playbook: playbook,
      selectedModuleIds: playbook.effectiveModuleSelection(
        profile.defaultModuleIds,
      ),
      targetAttendeeCount: target,
      structureConfig: profile.structureConfig,
      compatibilityAffectsRanking: profile.compatibilityAffectsRankingByDefault,
      revealShowsStandings: profile.revealShowsStandings,
    );
  }

  factory EventSuccessHostDraft.fromFormat(
    EventFormatSnapshot format, {
    int? targetAttendeeCount,
  }) {
    final profile = EventSuccessActivityProfile.forFormat(
      format,
      targetAttendeeCount: targetAttendeeCount,
    );
    return EventSuccessHostDraft(
      playbook: profile.playbook,
      selectedModuleIds: profile.playbook.effectiveModuleSelection(
        profile.defaultModuleIds,
      ),
      targetAttendeeCount:
          targetAttendeeCount ??
          ((profile.playbook.capacity.min + profile.playbook.capacity.max) / 2)
              .round(),
      structureConfig: profile.structureConfig,
      compatibilityAffectsRanking: profile.compatibilityAffectsRankingByDefault,
      revealShowsStandings: profile.revealShowsStandings,
    );
  }

  final EventSuccessPlaybook playbook;
  final Set<String> selectedModuleIds;
  final int targetAttendeeCount;
  final EventSuccessStructureConfig structureConfig;
  final String hostGoal;
  final bool wingmanRequestsEnabled;
  final bool contextualOpenersEnabled;
  final bool compatibilityAffectsRanking;
  final EventSuccessQuestionnaireConfig questionnaireConfig;
  final EventSuccessConversationGraphConsentMode conversationGraphConsentMode;

  /// Whether the host lets friends sign up as one group. It counts only while
  /// [canSignUpTogether], so changing the groups and back keeps the choice.
  final bool signUpTogether;

  /// Whether people who signed up together could stay in one group: there are
  /// groups, and they don't change every round.
  bool get canSignUpTogether =>
      structureConfig.unitKind != EventSuccessUnitKind.wholeGroup &&
      structureConfig.rotationIntervalMinutes == null &&
      !isModuleSelected(EventSuccessModuleCatalog.guidedRotations.id);

  /// Who one sign-up is for; a pair or team fills exactly one group.
  EventEntrySettings get entry => signUpTogether && canSignUpTogether
      ? EventEntrySettings.together(structureConfig.unitSize)
      : const EventEntrySettings.person();

  /// How the event moves on and what it records, once the host has chosen;
  /// null while it runs the way its format does.
  final EventProgression? progression;
  final EventResultSettings? result;

  /// Matches or stage turns instead of rounds that everyone changes at once.
  bool get hasContests => progression?.kind.hasContests ?? false;

  /// What an event of this format, run this way, can tell its guests. The
  /// server refuses the rest.
  Set<EventRunMessage> messagesFor(EventSuccessActivityProfile profile) {
    // A message would give away groups the host reveals on screen.
    final secret = isModuleSelected(EventSuccessModuleCatalog.liveReveal.id);
    final moves = switch (progression?.kind) {
      null => profile.durationShape != EventSuccessDurationShape.continuous,
      final kind => kind != EventProgressionKind.continuous,
    };
    final hasResults = switch (result?.kind) {
      null =>
        profile.unitOutcome == EventSuccessUnitOutcome.score ||
            profile.unitOutcome == EventSuccessUnitOutcome.rank,
      final kind =>
        kind != EventResultKind.none && kind != EventResultKind.completion,
    };
    return {
      if (!secret &&
          (hasContests ||
              structureConfig.unitKind != EventSuccessUnitKind.wholeGroup))
        EventRunMessage.start,
      if (!secret && moves) EventRunMessage.upNext,
      if (hasResults) EventRunMessage.results,
    };
  }

  /// Moves the event on another way, with a result that way can use. Matches
  /// and turns have their own schedule, so rotations end with them.
  EventSuccessHostDraft withProgression(
    EventProgression next, {
    required EventSuccessUnitOutcome formatOutcome,
  }) {
    final kind = next.kind;
    final before = result;
    final EventResultSettings after;
    if (kind.hasMatches) {
      after =
          (before?.kind == EventResultKind.match
                  ? before!
                  : const EventResultSettings(kind: EventResultKind.match))
              // Someone has to go through from a knockout match.
              .copyWith(allowDraw: kind.hasKnockout ? false : null);
    } else if (kind == EventProgressionKind.turns) {
      after = switch (before?.kind) {
        EventResultKind.judged || EventResultKind.none => before!,
        _ => const EventResultSettings(kind: EventResultKind.judged),
      };
    } else {
      after = EventResultSettings(
        kind: switch (formatOutcome) {
          EventSuccessUnitOutcome.none => EventResultKind.none,
          EventSuccessUnitOutcome.completion => EventResultKind.completion,
          EventSuccessUnitOutcome.score => EventResultKind.points,
          EventSuccessUnitOutcome.rank => EventResultKind.rank,
        },
      );
    }
    final moved = kind.hasContests
        ? withModuleSelection(
            EventSuccessModuleCatalog.guidedRotations.id,
            false,
          )
        : this;
    return moved
        .copyWith(
          progression: next.advancePerPool < next.poolSize
              ? next
              : next.copyWith(advancePerPool: next.poolSize - 1),
          result: after,
          structureConfig: kind.hasContests
              ? moved.structureConfig.copyWith(rotationIntervalMinutes: null)
              : null,
        )
        .withPlacesToPlay();
  }

  /// Matches need a place to be played at, so an event that has none starts
  /// with one the host can see and change.
  EventSuccessHostDraft withPlacesToPlay() =>
      (progression?.kind.hasMatches ?? false) &&
          structureConfig.resourceCapacity?.concurrentUnits == null
      ? withCourts(1)
      : this;

  /// How many matches can be played at once.
  EventSuccessHostDraft withCourts(int courts) => copyWith(
    structureConfig: structureConfig.copyWith(
      resourceCapacity: EventSuccessResourceCapacity(
        concurrentUnits: courts,
        resourceLabelId: EventSuccessResourceLabelId.court,
        seatsPerUnit: null,
      ),
    ),
  );

  /// Whether the live reveal can show score or rank standings on its own,
  /// without a pod or rotation assignment to reveal. Mirrors the runtime's
  /// standings-reveal gate.
  final bool revealShowsStandings;

  Set<String> get effectiveSelectedModuleIds =>
      playbook.effectiveModuleSelection(selectedModuleIds);

  bool isModuleSelected(String moduleId) =>
      effectiveSelectedModuleIds.contains(moduleId);

  EventSuccessHostDraft withModuleSelection(String moduleId, bool selected) {
    final nextIds = {...selectedModuleIds};
    if (selected) {
      nextIds.add(moduleId);
    } else {
      nextIds.remove(moduleId);
    }
    final next = copyWith(selectedModuleIds: nextIds);
    return selected && moduleId == EventSuccessModuleCatalog.guidedRotations.id
        ? next.normalizedForSelectedModules()
        : next;
  }

  EventSuccessHostDraft normalizeForFormat(EventFormatSnapshot format) {
    final profile = EventSuccessActivityProfile.forFormat(
      format,
      targetAttendeeCount: targetAttendeeCount,
    );
    final compatibleSelectedIds = selectedModuleIds
        .where(profile.isSelectable)
        .where(profile.playbook.moduleIds.contains)
        .toSet();
    final selectedIds = compatibleSelectedIds;
    return copyWith(
      playbook: profile.playbook,
      selectedModuleIds: selectedIds,
      structureConfig:
          structureConfig.isLegacyDefault ||
              (format.interactionModel == EventInteractionModel.teamRotations &&
                  structureConfig.isDeprecatedTeamRotationDefault)
          ? profile.structureConfig
          : structureConfig,
      compatibilityAffectsRanking:
          selectedIds.contains(
            EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
          ) &&
          (compatibilityAffectsRanking ||
              profile.compatibilityAffectsRankingByDefault),
      revealShowsStandings: profile.revealShowsStandings,
    ).normalizedForSelectedModules();
  }

  /// Applies invariants shared by the current Flutter editor and assignment
  /// backend. The owner-review people-mix projection is not wired here: the
  /// live guided-rotation engine remains pair-only until that design and its
  /// backend topology are approved together.
  EventSuccessHostDraft normalizedForSelectedModules() {
    if (!selectedModuleIds.contains(
      EventSuccessModuleCatalog.guidedRotations.id,
    )) {
      return this;
    }
    if (structureConfig.unitKind == EventSuccessUnitKind.pairs &&
        structureConfig.unitSize == 2 &&
        structureConfig.rotationIntervalMinutes != null) {
      return this;
    }
    return copyWith(
      structureConfig: structureConfig.copyWith(
        unitKind: EventSuccessUnitKind.pairs,
        unitSize: 2,
        unitCount: null,
        rotationIntervalMinutes: structureConfig.rotationIntervalMinutes ?? 15,
      ),
    );
  }

  EventSuccessHostDraft copyWith({
    EventSuccessPlaybook? playbook,
    Set<String>? selectedModuleIds,
    int? targetAttendeeCount,
    EventSuccessStructureConfig? structureConfig,
    String? hostGoal,
    bool? wingmanRequestsEnabled,
    bool? contextualOpenersEnabled,
    bool? compatibilityAffectsRanking,
    EventSuccessQuestionnaireConfig? questionnaireConfig,
    EventSuccessConversationGraphConsentMode? conversationGraphConsentMode,
    bool? signUpTogether,
    EventProgression? progression,
    EventResultSettings? result,
    bool? revealShowsStandings,
  }) {
    final resolvedPlaybook = playbook ?? this.playbook;
    final resolvedIds = selectedModuleIds ?? this.selectedModuleIds;
    final resolvedTargetAttendeeCount =
        targetAttendeeCount ?? this.targetAttendeeCount;
    final resolvedModuleIds = resolvedPlaybook.effectiveModuleSelection(
      resolvedIds,
    );
    final canUseCompatibilityRanking = resolvedModuleIds.contains(
      EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
    );
    final selectionChanged = playbook != null || selectedModuleIds != null;
    return EventSuccessHostDraft(
      playbook: resolvedPlaybook,
      selectedModuleIds: resolvedModuleIds,
      targetAttendeeCount: resolvedTargetAttendeeCount,
      structureConfig:
          structureConfig?.normalizedForTarget(resolvedTargetAttendeeCount) ??
          this.structureConfig.normalizedForTarget(resolvedTargetAttendeeCount),
      hostGoal: hostGoal ?? this.hostGoal,
      wingmanRequestsEnabled: selectionChanged
          ? resolvedModuleIds.contains(
              EventSuccessModuleCatalog.wingmanRequests.id,
            )
          : wingmanRequestsEnabled ?? this.wingmanRequestsEnabled,
      contextualOpenersEnabled: selectionChanged
          ? resolvedModuleIds.contains(
              EventSuccessModuleCatalog.contextualOpeners.id,
            )
          : contextualOpenersEnabled ?? this.contextualOpenersEnabled,
      compatibilityAffectsRanking:
          canUseCompatibilityRanking &&
          (compatibilityAffectsRanking ?? this.compatibilityAffectsRanking),
      questionnaireConfig: questionnaireConfig ?? this.questionnaireConfig,
      conversationGraphConsentMode:
          conversationGraphConsentMode ?? this.conversationGraphConsentMode,
      signUpTogether: signUpTogether ?? this.signUpTogether,
      progression: progression ?? this.progression,
      result: result ?? this.result,
      revealShowsStandings: revealShowsStandings ?? this.revealShowsStandings,
    );
  }

  List<String> get readinessIssues {
    final issues = <String>[];
    if (!playbook.capacity.contains(targetAttendeeCount)) {
      issues.add(
        'Target attendance should stay within ${playbook.capacity.min}-${playbook.capacity.max} for this format.',
      );
    }
    if (hostGoal.trim().isEmpty) {
      issues.add('Add a host goal before saving the live guide.');
    }
    if (selectedModuleIds.contains(
          EventSuccessModuleCatalog.guidedRotations.id,
        ) &&
        (structureConfig.unitKind != EventSuccessUnitKind.pairs ||
            structureConfig.unitSize != 2)) {
      issues.add('Guided rotations require two-person pairs.');
    } else if (selectedModuleIds.contains(
          EventSuccessModuleCatalog.guidedRotations.id,
        ) &&
        structureConfig.rotationIntervalMinutes == null) {
      issues.add('Add a rotation cadence before using guided rotations.');
    }
    if (selectedModuleIds.contains(EventSuccessModuleCatalog.liveReveal.id) &&
        !revealShowsStandings &&
        !selectedModuleIds.contains(
          EventSuccessModuleCatalog.guidedRotations.id,
        ) &&
        !selectedModuleIds.contains(EventSuccessModuleCatalog.microPods.id)) {
      issues.add('Live reveal needs a pod or rotation tool selected.');
    }
    if (structureConfig.sensitiveAttributesNotOffered.isNotEmpty) {
      issues.add(
        'Gender and age band can only shape pairs, teams or tables. Remove them or change how people are grouped.',
      );
    }
    if (wingmanRequestsEnabled &&
        !selectedModuleIds.contains(
          EventSuccessModuleCatalog.wingmanRequests.id,
        )) {
      issues.add(
        'Host-help requests are enabled, but the host-help tool is not selected.',
      );
    }
    if (contextualOpenersEnabled &&
        !selectedModuleIds.contains(
          EventSuccessModuleCatalog.contextualOpeners.id,
        )) {
      issues.add(
        'First-message openers are enabled, but the conversation tool is not selected.',
      );
    }
    return issues;
  }
}

/// @internal Waiting for the owner: should the group-size choice in setup also turn the pods or rotations tool on and off?
extension EventSuccessHostDraftPeopleMix on EventSuccessHostDraft {
  /// Reconciles the legacy grouping module ids with the visible structure.
  ///
  /// This is a presentation projection only: persisted ids and structure
  /// fields keep their existing schema, while the host sees one decision.
  EventSuccessHostDraft normalizedForPeopleMix() =>
      withPeopleMixStructure(structureConfig);

  EventSuccessHostDraft withPeopleMixUnitKind(EventSuccessUnitKind unitKind) {
    final nextStructure = switch (unitKind) {
      EventSuccessUnitKind.wholeGroup => structureConfig.copyWith(
        unitKind: unitKind,
        unitSize: targetAttendeeCount,
        unitCount: 1,
        rotationIntervalMinutes: null,
        balanceActivityAttributes: const [],
        clusterActivityAttributes: const [],
      ),
      EventSuccessUnitKind.pods => structureConfig.copyWith(
        unitKind: unitKind,
        unitSize: structureConfig.unitSize.clamp(3, 8).toInt(),
        unitCount: null,
        rotationIntervalMinutes: null,
      ),
      EventSuccessUnitKind.pairs => structureConfig.copyWith(
        unitKind: unitKind,
        unitSize: 2,
        unitCount: null,
        rotationIntervalMinutes: structureConfig.rotationIntervalMinutes ?? 15,
      ),
      EventSuccessUnitKind.teams => structureConfig.copyWith(
        unitKind: unitKind,
        unitSize: structureConfig.unitSize.clamp(3, 8).toInt(),
        unitCount: null,
        rotationIntervalMinutes: structureConfig.rotationIntervalMinutes ?? 15,
      ),
      EventSuccessUnitKind.tables => structureConfig.copyWith(
        unitKind: unitKind,
        unitSize: structureConfig.unitSize.clamp(3, 8).toInt(),
        rotationIntervalMinutes: structureConfig.rotationIntervalMinutes ?? 30,
      ),
    };
    return withPeopleMixStructure(nextStructure);
  }

  EventSuccessHostDraft withPeopleMixStructure(
    EventSuccessStructureConfig structure,
  ) {
    final selectedIds = {...effectiveSelectedModuleIds}
      ..remove(EventSuccessModuleCatalog.microPods.id)
      ..remove(EventSuccessModuleCatalog.guidedRotations.id);
    switch (structure.unitKind) {
      case EventSuccessUnitKind.wholeGroup:
        break;
      case EventSuccessUnitKind.pods:
        if (playbook.moduleIds.contains(
          EventSuccessModuleCatalog.microPods.id,
        )) {
          selectedIds.add(EventSuccessModuleCatalog.microPods.id);
        }
      case EventSuccessUnitKind.pairs ||
          EventSuccessUnitKind.teams ||
          EventSuccessUnitKind.tables:
        if (structure.rotationIntervalMinutes != null &&
            playbook.moduleIds.contains(
              EventSuccessModuleCatalog.guidedRotations.id,
            )) {
          selectedIds.add(EventSuccessModuleCatalog.guidedRotations.id);
        }
    }
    return copyWith(selectedModuleIds: selectedIds, structureConfig: structure);
  }
}
