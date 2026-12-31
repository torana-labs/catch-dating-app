// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_success_plan.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_EventSuccessPlan _$EventSuccessPlanFromJson(
  Map<String, dynamic> json,
) => _EventSuccessPlan(
  id: json['id'] as String,
  eventId: json['eventId'] as String,
  organizerId: json['organizerId'] as String,
  layoutId: json['layoutId'] as String?,
  playbookId: json['playbookId'] as String,
  selectedModuleIds: (json['selectedModuleIds'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  targetAttendeeCount: (json['targetAttendeeCount'] as num).toInt(),
  structureConfig: json['structureConfig'] == null
      ? const EventSuccessStructureConfig.legacyDefault()
      : EventSuccessStructureConfig.fromJson(
          json['structureConfig'] as Map<String, dynamic>,
        ),
  entry: json['entry'] == null
      ? null
      : EventEntrySettings.fromJson(json['entry'] as Map<String, dynamic>),
  progression: json['progression'] == null
      ? null
      : EventProgression.fromJson(json['progression'] as Map<String, dynamic>),
  result: json['result'] == null
      ? null
      : EventResultSettings.fromJson(json['result'] as Map<String, dynamic>),
  messages: json['messages'] == null
      ? const <EventRunMessage>{}
      : EventRunMessage.fromJson(json['messages']),
  guestPhotos: json['guestPhotos'] as bool? ?? false,
  hostGoal: json['hostGoal'] as String,
  wingmanRequestsEnabled: json['wingmanRequestsEnabled'] as bool? ?? true,
  contextualOpenersEnabled: json['contextualOpenersEnabled'] as bool? ?? true,
  compatibilityAffectsRanking:
      json['compatibilityAffectsRanking'] as bool? ?? false,
  questionnaireConfig: json['questionnaireConfig'] == null
      ? const EventSuccessQuestionnaireConfig.defaultTemplate()
      : EventSuccessQuestionnaireConfig.fromJson(
          json['questionnaireConfig'] as Map<String, dynamic>?,
        ),
  conversationGraphConsentMode:
      $enumDecodeNullable(
        _$EventSuccessConversationGraphConsentModeEnumMap,
        json['conversationGraphConsentMode'],
      ) ??
      EventSuccessConversationGraphConsentMode.optIn,
  activeStepIndex: (json['activeStepIndex'] as num?)?.toInt() ?? 0,
  stepOverrides: (json['stepOverrides'] as List<dynamic>?)
      ?.map((e) => EventSuccessPlanStep.fromJson(e as Map<String, dynamic>))
      .toList(),
  stepStartedAtMs: (json['stepStartedAtMs'] as num?)?.toInt(),
  pausedAtMs: (json['pausedAtMs'] as num?)?.toInt(),
  crawlStopChanges: (json['crawlStopChanges'] as List<dynamic>?)
      ?.map(
        (e) => EventSuccessCrawlStopChange.fromJson(e as Map<String, dynamic>),
      )
      .toList(),
  liveControlRevision: (json['liveControlRevision'] as num?)?.toInt() ?? 0,
  assignmentDraftRevision:
      (json['assignmentDraftRevision'] as num?)?.toInt() ?? 0,
  publishedRotationRoundIndex:
      (json['publishedRotationRoundIndex'] as num?)?.toInt() ?? -1,
  publishedRevealRoundIndex:
      (json['publishedRevealRoundIndex'] as num?)?.toInt() ?? -1,
  status:
      $enumDecodeNullable(_$EventSuccessPlanStatusEnumMap, json['status']) ??
      EventSuccessPlanStatus.setup,
  revealStatus:
      $enumDecodeNullable(
        _$EventSuccessRevealStatusEnumMap,
        json['revealStatus'],
      ) ??
      EventSuccessRevealStatus.idle,
  activeRevealRoundIndex:
      (json['activeRevealRoundIndex'] as num?)?.toInt() ?? 0,
  revealStartedAt: const NullableTimestampConverter().fromJson(
    json['revealStartedAt'],
  ),
  attendeePrompt: json['attendeePrompt'] as String?,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  updatedAt: const TimestampConverter().fromJson(json['updatedAt']),
  frozenAt: const NullableTimestampConverter().fromJson(json['frozenAt']),
  completedAt: const NullableTimestampConverter().fromJson(json['completedAt']),
);

Map<String, dynamic> _$EventSuccessPlanToJson(_EventSuccessPlan instance) =>
    <String, dynamic>{
      'eventId': instance.eventId,
      'organizerId': instance.organizerId,
      'layoutId': instance.layoutId,
      'playbookId': instance.playbookId,
      'selectedModuleIds': instance.selectedModuleIds,
      'targetAttendeeCount': instance.targetAttendeeCount,
      'structureConfig': instance.structureConfig.toJson(),
      'entry': instance.entry?.toJson(),
      'progression': instance.progression?.toJson(),
      'result': instance.result?.toJson(),
      'messages': EventRunMessage.toJson(instance.messages),
      'guestPhotos': instance.guestPhotos,
      'hostGoal': instance.hostGoal,
      'wingmanRequestsEnabled': instance.wingmanRequestsEnabled,
      'contextualOpenersEnabled': instance.contextualOpenersEnabled,
      'compatibilityAffectsRanking': instance.compatibilityAffectsRanking,
      'questionnaireConfig': instance.questionnaireConfig.toJson(),
      'conversationGraphConsentMode':
          _$EventSuccessConversationGraphConsentModeEnumMap[instance
              .conversationGraphConsentMode]!,
      'activeStepIndex': instance.activeStepIndex,
      'stepOverrides': instance.stepOverrides?.map((e) => e.toJson()).toList(),
      'stepStartedAtMs': instance.stepStartedAtMs,
      'pausedAtMs': instance.pausedAtMs,
      'crawlStopChanges': instance.crawlStopChanges
          ?.map((e) => e.toJson())
          .toList(),
      'liveControlRevision': instance.liveControlRevision,
      'assignmentDraftRevision': instance.assignmentDraftRevision,
      'publishedRotationRoundIndex': instance.publishedRotationRoundIndex,
      'publishedRevealRoundIndex': instance.publishedRevealRoundIndex,
      'status': _$EventSuccessPlanStatusEnumMap[instance.status]!,
      'revealStatus': _$EventSuccessRevealStatusEnumMap[instance.revealStatus]!,
      'activeRevealRoundIndex': instance.activeRevealRoundIndex,
      'revealStartedAt': const NullableTimestampConverter().toJson(
        instance.revealStartedAt,
      ),
      'attendeePrompt': instance.attendeePrompt,
      'createdAt': const TimestampConverter().toJson(instance.createdAt),
      'updatedAt': const TimestampConverter().toJson(instance.updatedAt),
      'frozenAt': const NullableTimestampConverter().toJson(instance.frozenAt),
      'completedAt': const NullableTimestampConverter().toJson(
        instance.completedAt,
      ),
    };

const _$EventSuccessConversationGraphConsentModeEnumMap = {
  EventSuccessConversationGraphConsentMode.optIn: 'optIn',
  EventSuccessConversationGraphConsentMode.optOut: 'optOut',
};

const _$EventSuccessPlanStatusEnumMap = {
  EventSuccessPlanStatus.setup: 'setup',
  EventSuccessPlanStatus.live: 'live',
  EventSuccessPlanStatus.complete: 'complete',
};

const _$EventSuccessRevealStatusEnumMap = {
  EventSuccessRevealStatus.idle: 'idle',
  EventSuccessRevealStatus.countingDown: 'countingDown',
  EventSuccessRevealStatus.revealed: 'revealed',
};

_EventSuccessCrawlStopChange _$EventSuccessCrawlStopChangeFromJson(
  Map<String, dynamic> json,
) => _EventSuccessCrawlStopChange(
  stopId: json['stopId'] as String,
  title: json['title'] as String,
  address: json['address'] as String?,
  changedAtMs: (json['changedAtMs'] as num).toInt(),
);

Map<String, dynamic> _$EventSuccessCrawlStopChangeToJson(
  _EventSuccessCrawlStopChange instance,
) => <String, dynamic>{
  'stopId': instance.stopId,
  'title': instance.title,
  'address': instance.address,
  'changedAtMs': instance.changedAtMs,
};

_EventSuccessPlanStep _$EventSuccessPlanStepFromJson(
  Map<String, dynamic> json,
) => _EventSuccessPlanStep(
  stepId: json['stepId'] as String,
  title: json['title'] as String,
  durationMinutes: (json['durationMinutes'] as num).toInt(),
  hostInstruction: json['hostInstruction'] as String? ?? '',
  attendeeExperience: json['attendeeExperience'] as String? ?? '',
  stage:
      $enumDecodeNullable(
        _$EventSuccessStageEnumMap,
        json['stage'],
        unknownValue: EventSuccessStage.activity,
      ) ??
      EventSuccessStage.activity,
  moduleIds:
      (json['moduleIds'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
);

Map<String, dynamic> _$EventSuccessPlanStepToJson(
  _EventSuccessPlanStep instance,
) => <String, dynamic>{
  'stepId': instance.stepId,
  'title': instance.title,
  'durationMinutes': instance.durationMinutes,
  'hostInstruction': instance.hostInstruction,
  'attendeeExperience': instance.attendeeExperience,
  'stage': _$EventSuccessStageEnumMap[instance.stage]!,
  'moduleIds': instance.moduleIds,
};

const _$EventSuccessStageEnumMap = {
  EventSuccessStage.before: 'before',
  EventSuccessStage.arrival: 'arrival',
  EventSuccessStage.opening: 'opening',
  EventSuccessStage.activity: 'activity',
  EventSuccessStage.mixing: 'mixing',
  EventSuccessStage.closing: 'closing',
  EventSuccessStage.after: 'after',
  EventSuccessStage.hostDebrief: 'hostDebrief',
};

_EventSuccessFeedback _$EventSuccessFeedbackFromJson(
  Map<String, dynamic> json,
) => _EventSuccessFeedback(
  id: json['id'] as String,
  eventId: json['eventId'] as String,
  organizerId: json['organizerId'] as String,
  uid: json['uid'] as String,
  welcomeRating: (json['welcomeRating'] as num).toInt(),
  structureRating: (json['structureRating'] as num).toInt(),
  metNewPeopleCount: (json['metNewPeopleCount'] as num?)?.toInt(),
  safetyConcern: json['safetyConcern'] as bool? ?? false,
  privateNote: json['privateNote'] as String?,
  createdAt: const TimestampConverter().fromJson(json['createdAt']),
  updatedAt: const TimestampConverter().fromJson(json['updatedAt']),
);

Map<String, dynamic> _$EventSuccessFeedbackToJson(
  _EventSuccessFeedback instance,
) => <String, dynamic>{
  'eventId': instance.eventId,
  'organizerId': instance.organizerId,
  'uid': instance.uid,
  'welcomeRating': instance.welcomeRating,
  'structureRating': instance.structureRating,
  'metNewPeopleCount': ?instance.metNewPeopleCount,
  'safetyConcern': instance.safetyConcern,
  'privateNote': instance.privateNote,
  'createdAt': const TimestampConverter().toJson(instance.createdAt),
  'updatedAt': const TimestampConverter().toJson(instance.updatedAt),
};
