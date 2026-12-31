import 'dart:math' as math;

import 'package:catch_events/events.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_platform/firebase/firestore_converters.dart';
import 'package:collection/collection.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'event_success_plan.freezed.dart';
part 'event_success_plan.g.dart';

enum EventSuccessPlanStatus { setup, live, complete }

enum EventSuccessRevealStatus { idle, countingDown, revealed }

@freezed
abstract class EventSuccessPlan with _$EventSuccessPlan {
  const EventSuccessPlan._();

  const factory EventSuccessPlan({
    @JsonKey(includeToJson: false) required String id,
    required String eventId,
    required String organizerId,
    String? layoutId,
    required String playbookId,
    required List<String> selectedModuleIds,
    required int targetAttendeeCount,
    @Default(EventSuccessStructureConfig.legacyDefault())
    EventSuccessStructureConfig structureConfig,

    /// Who one sign-up is for; null on plans that predate it, where everyone
    /// comes alone.
    EventEntrySettings? entry,

    /// How the event moves on and what it records; null on plans that run the
    /// way their format does.
    EventProgression? progression,
    EventResultSettings? result,

    /// What the event tells its guests by itself, and whether guests who
    /// checked in can add photos. Both can change after guests have booked.
    @JsonKey(fromJson: EventRunMessage.fromJson, toJson: EventRunMessage.toJson)
    @Default(<EventRunMessage>{})
    Set<EventRunMessage> messages,
    @Default(false) bool guestPhotos,
    required String hostGoal,
    @Default(true) bool wingmanRequestsEnabled,
    @Default(true) bool contextualOpenersEnabled,
    @Default(false) bool compatibilityAffectsRanking,
    @Default(EventSuccessQuestionnaireConfig.defaultTemplate())
    EventSuccessQuestionnaireConfig questionnaireConfig,
    @Default(EventSuccessConversationGraphConsentMode.optIn)
    EventSuccessConversationGraphConsentMode conversationGraphConsentMode,
    @Default(0) int activeStepIndex,

    /// The host's edited run of show; null while it follows the playbook.
    List<EventSuccessPlanStep>? stepOverrides,

    /// Server milliseconds the active step started, moved later by paused
    /// spans; null on plans that predate it, whose time follows the
    /// schedule.
    int? stepStartedAtMs,

    /// Server milliseconds the active step was paused; null while it runs.
    int? pausedAtMs,

    /// Crawl stops the host changed on the night, by itinerary item id;
    /// null while the route is the itinerary as published.
    List<EventSuccessCrawlStopChange>? crawlStopChanges,
    @Default(0) int liveControlRevision,
    @Default(0) int assignmentDraftRevision,
    @Default(-1) int publishedRotationRoundIndex,
    @Default(-1) int publishedRevealRoundIndex,
    @Default(EventSuccessPlanStatus.setup) EventSuccessPlanStatus status,
    @Default(EventSuccessRevealStatus.idle)
    EventSuccessRevealStatus revealStatus,
    @Default(0) int activeRevealRoundIndex,
    @NullableTimestampConverter() DateTime? revealStartedAt,
    String? attendeePrompt,
    @TimestampConverter() required DateTime createdAt,
    @TimestampConverter() required DateTime updatedAt,
    @NullableTimestampConverter() DateTime? frozenAt,
    @NullableTimestampConverter() DateTime? completedAt,
  }) = _EventSuccessPlan;

  factory EventSuccessPlan.fromJson(Map<String, dynamic> json) =>
      _$EventSuccessPlanFromJson(json);

  factory EventSuccessPlan.defaultForEvent(
    Event event, {
    required DateTime now,
  }) {
    final draft = EventSuccessHostDraft.fromFormat(
      event.eventFormat,
      targetAttendeeCount: math.max(1, event.capacityLimit),
    );
    return EventSuccessPlan.fromDraft(
      id: event.id,
      eventId: event.id,
      organizerId: event.organizerId,
      draft: draft,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory EventSuccessPlan.fromDraft({
    required String id,
    required String eventId,
    required String organizerId,
    String? layoutId,
    required EventSuccessHostDraft draft,
    required DateTime createdAt,
    required DateTime updatedAt,
    int activeStepIndex = 0,
    EventSuccessPlanStatus status = EventSuccessPlanStatus.setup,
    DateTime? frozenAt,
    DateTime? completedAt,
    String? attendeePrompt,
  }) {
    final selectedModuleIds = draft.playbook.effectiveModuleSelection(
      draft.selectedModuleIds,
    );
    return EventSuccessPlan(
      id: id,
      eventId: eventId,
      organizerId: organizerId,
      layoutId: layoutId,
      playbookId: draft.playbook.id,
      selectedModuleIds: _stableModuleIds(selectedModuleIds),
      targetAttendeeCount: draft.targetAttendeeCount,
      structureConfig: draft.structureConfig,
      entry: draft.entry,
      progression: draft.progression,
      result: draft.result,
      hostGoal: _persistedHostGoal(draft),
      // Legacy flags intentionally use their hardcoded `true` defaults.
      compatibilityAffectsRanking: draft.compatibilityAffectsRanking,
      questionnaireConfig: draft.questionnaireConfig.normalized(),
      conversationGraphConsentMode: draft.conversationGraphConsentMode,
      activeStepIndex: activeStepIndex,
      status: status,
      attendeePrompt: attendeePrompt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      frozenAt: frozenAt,
      completedAt: completedAt,
    );
  }

  EventSuccessPlaybook get playbook =>
      EventSuccessPlaybookLibrary.byIdOrDefault(playbookId);

  Set<String> get effectiveSelectedModuleIds =>
      playbook.effectiveModuleSelection(selectedModuleIds);

  EventSuccessHostDraft get hostDraft => EventSuccessHostDraft(
    playbook: playbook,
    selectedModuleIds: effectiveSelectedModuleIds,
    targetAttendeeCount: targetAttendeeCount,
    structureConfig: structureConfig,
    hostGoal: hostGoal,
    compatibilityAffectsRanking: compatibilityAffectsRanking,
    questionnaireConfig: questionnaireConfig,
    conversationGraphConsentMode: conversationGraphConsentMode,
    signUpTogether:
        (entry?.kind ?? EventEntryKind.person) != EventEntryKind.person,
    progression: progression,
    result: result,
  );

  /// This plan run the way [draft] says: how the event moves on, what it
  /// records, who signs up together and the groups that follow from them.
  /// Messages that way can't send are turned off.
  EventSuccessPlan runningAs(
    EventSuccessHostDraft draft,
    EventSuccessActivityProfile profile,
  ) => copyWith(
    selectedModuleIds:
        const SetEquality<String>().equals(
          draft.selectedModuleIds,
          hostDraft.selectedModuleIds,
        )
        ? selectedModuleIds
        : _stableModuleIds(draft.selectedModuleIds),
    structureConfig: draft.structureConfig,
    entry: draft.entry == hostDraft.entry ? entry : draft.entry,
    progression: draft.progression,
    result: draft.result,
    messages: messages.intersection(draft.messagesFor(profile)),
  );

  bool hasModule(String moduleId) =>
      effectiveSelectedModuleIds.contains(moduleId);

  /// Reveal end time derived from the server-anchored [revealStartedAt] plus
  /// the persisted countdown duration. Keeping this derived — rather than a
  /// stored field written from the host device clock — means every device
  /// computes the same end time from one server-authoritative anchor.
  DateTime? get revealEndsAt {
    final startedAt = revealStartedAt;
    if (startedAt == null) return null;
    return startedAt.add(
      Duration(seconds: structureConfig.revealCountdownSeconds),
    );
  }

  bool isRevealCountdownRunning(DateTime now) =>
      revealStatus == EventSuccessRevealStatus.countingDown &&
      revealEndsAt != null &&
      revealEndsAt!.isAfter(now);

  Duration revealRemaining(DateTime now) {
    final endsAt = revealEndsAt;
    if (endsAt == null || !endsAt.isAfter(now)) return Duration.zero;
    return endsAt.difference(now);
  }

  double revealProgress(DateTime now) {
    if (revealStatus == EventSuccessRevealStatus.revealed) return 1;
    final startedAt = revealStartedAt;
    final endsAt = revealEndsAt;
    if (revealStatus != EventSuccessRevealStatus.countingDown ||
        startedAt == null ||
        endsAt == null ||
        !endsAt.isAfter(startedAt)) {
      return 0;
    }
    final totalMs = endsAt.difference(startedAt).inMilliseconds;
    final elapsedMs = now.difference(startedAt).inMilliseconds;
    return (elapsedMs / totalMs).clamp(0, 1).toDouble();
  }

  int revealedThroughRoundIndex(DateTime now) {
    if (revealStatus == EventSuccessRevealStatus.countingDown &&
        !isRevealCountdownRunning(now) &&
        revealEndsAt != null) {
      return math.max(
        publishedRevealRoundIndex,
        math.max(0, activeRevealRoundIndex),
      );
    }
    return publishedRevealRoundIndex;
  }

  bool isRoundRevealed(int roundIndex, DateTime now) =>
      roundIndex <= revealedThroughRoundIndex(now);

  String attendeePromptFor(Event event) {
    final configured = attendeePrompt?.trim();
    if (configured != null && configured.isNotEmpty) return configured;
    return EventSuccessActivityProfile.forFormat(
      event.eventFormat,
      targetAttendeeCount: targetAttendeeCount,
    ).defaultAttendeePrompt;
  }
}

String _persistedHostGoal(EventSuccessHostDraft draft) {
  final normalized = draft.hostGoal.trim();
  if (normalized.isNotEmpty) return normalized;
  return EventSuccessHostDraft.fromPlaybook(
    draft.playbook,
    targetAttendeeCount: draft.targetAttendeeCount,
  ).hostGoal;
}

/// A crawl stop the host changed on the night through
/// `changeEventCrawlStop`.
@freezed
abstract class EventSuccessCrawlStopChange with _$EventSuccessCrawlStopChange {
  const factory EventSuccessCrawlStopChange({
    required String stopId,
    required String title,
    String? address,
    required int changedAtMs,
  }) = _EventSuccessCrawlStopChange;

  factory EventSuccessCrawlStopChange.fromJson(Map<String, dynamic> json) =>
      _$EventSuccessCrawlStopChangeFromJson(json);
}

/// One step of the host's edited run of show, as `saveEventPlanStep`
/// stores it on the plan.
@freezed
abstract class EventSuccessPlanStep with _$EventSuccessPlanStep {
  const EventSuccessPlanStep._();

  const factory EventSuccessPlanStep({
    required String stepId,
    required String title,
    required int durationMinutes,
    @Default('') String hostInstruction,
    @Default('') String attendeeExperience,
    @JsonKey(unknownEnumValue: EventSuccessStage.activity)
    @Default(EventSuccessStage.activity)
    EventSuccessStage stage,
    @Default(<String>[]) List<String> moduleIds,
  }) = _EventSuccessPlanStep;

  factory EventSuccessPlanStep.fromJson(Map<String, dynamic> json) =>
      _$EventSuccessPlanStepFromJson(json);

  /// A playbook step as the first edit sends it, with its derived id.
  factory EventSuccessPlanStep.fromRunOfShow(
    EventRunOfShowStep step, {
    required int index,
  }) => EventSuccessPlanStep(
    stepId: step.id ?? 'playbook-$index',
    title: step.title,
    durationMinutes: step.durationMinutes,
    hostInstruction: step.hostInstruction,
    attendeeExperience: step.attendeeExperience,
    stage: step.stage,
    moduleIds: step.moduleIds,
  );

  EventRunOfShowStep get runOfShowStep => EventRunOfShowStep(
    id: stepId,
    stage: stage,
    title: title,
    hostInstruction: hostInstruction,
    attendeeExperience: attendeeExperience,
    durationMinutes: durationMinutes < 1 ? 1 : durationMinutes,
    moduleIds: moduleIds,
  );

  /// The callable's wire shape: empty text and lists are left out.
  Map<String, Object?> toCommandJson() => {
    'stepId': stepId,
    'title': title,
    'durationMinutes': durationMinutes,
    if (hostInstruction.isNotEmpty) 'hostInstruction': hostInstruction,
    if (attendeeExperience.isNotEmpty) 'attendeeExperience': attendeeExperience,
    'stage': stage.name,
    if (moduleIds.isNotEmpty) 'moduleIds': moduleIds,
  };
}

@freezed
abstract class EventSuccessFeedback with _$EventSuccessFeedback {
  const factory EventSuccessFeedback({
    @JsonKey(includeToJson: false) required String id,
    required String eventId,
    required String organizerId,
    required String uid,
    required int welcomeRating,
    required int structureRating,

    /// Null, and left out of the stored record, when the guest did not say.
    @JsonKey(includeIfNull: false) int? metNewPeopleCount,
    @Default(false) bool safetyConcern,
    String? privateNote,
    @TimestampConverter() required DateTime createdAt,
    @TimestampConverter() required DateTime updatedAt,
  }) = _EventSuccessFeedback;

  factory EventSuccessFeedback.fromJson(Map<String, dynamic> json) =>
      _$EventSuccessFeedbackFromJson(json);
}

String eventSuccessFeedbackId({required String eventId, required String uid}) =>
    '${eventId}_$uid';

List<String> _stableModuleIds(Iterable<String> ids) {
  final values = ids.toSet().toList()..sort();
  return List.unmodifiable(values);
}
