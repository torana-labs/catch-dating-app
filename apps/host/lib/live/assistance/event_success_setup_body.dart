import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_formats/domain/event_success_feature_state.dart';
import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_host_app/live/assistance/event_success_plan_text_field.dart';
import 'package:catch_host_app/live/assistance/event_success_questionnaire_config_editor.dart';
import 'package:catch_host_app/live/assistance/event_success_structure_config_editor.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef EventSuccessHostDraftUpdate =
    EventSuccessHostDraft Function(EventSuccessHostDraft current);

/// The live guide a new event starts with: its format, what the host wants from
/// it, and, once they customize it, every tool by when it is used.
///
/// Everything changes the draft at once; the page saves it.
class EventSuccessSetupBody extends StatefulWidget {
  const EventSuccessSetupBody({
    super.key,
    required this.draft,
    required this.eventFormat,
    required this.targetAttendeeCount,
    required this.attendeePrompt,
    required this.onChanged,
    required this.onAttendeePromptChanged,
    this.editable = true,
    this.onResetToRecommended,
  });

  final EventSuccessHostDraft draft;
  final EventFormatSnapshot eventFormat;
  final int targetAttendeeCount;
  final String? attendeePrompt;
  final ValueChanged<EventSuccessHostDraftUpdate> onChanged;
  final ValueChanged<String> onAttendeePromptChanged;
  final bool editable;

  /// Goes back to what the format suggests; null while nothing differs.
  final VoidCallback? onResetToRecommended;

  @override
  State<EventSuccessSetupBody> createState() => _EventSuccessSetupBodyState();
}

class _EventSuccessSetupBodyState extends State<EventSuccessSetupBody> {
  bool _customizingTools = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final draft = widget.draft;
    final editable = widget.editable;
    final profile = EventSuccessActivityProfile.forFormat(
      widget.eventFormat,
      targetAttendeeCount: widget.targetAttendeeCount,
    );
    final liveTools = profile.recommendations
        .where((recommendation) => recommendation.selectable)
        .where((recommendation) => recommendation.module.hostConfigurable)
        .toList(growable: false);
    final showStructureEditor =
        draft.isModuleSelected(EventSuccessModuleCatalog.microPods.id) ||
        draft.isModuleSelected(EventSuccessModuleCatalog.guidedRotations.id) ||
        draft.isModuleSelected(EventSuccessModuleCatalog.liveReveal.id) ||
        draft.structureConfig.unitKind != EventSuccessUnitKind.wholeGroup;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.eventSuccessEventSuccessHostSetupTitleYourPlan,
          action: editable
              ? CatchSectionAction(
                  label: _customizingTools
                      ? l10n.eventSuccessEventSuccessSetupBodyLabelDoneCustomizing
                      : l10n.eventSuccessEventSuccessSetupBodyLabelCustomizeTools,
                  onPressed: () =>
                      setState(() => _customizingTools = !_customizingTools),
                )
              : null,
          footer: CatchText(
            draft.playbook.summary,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            CatchFactRow(
              key: const ValueKey('eventSuccessFormatFirst'),
              label: l10n.eventSuccessEventSuccessSetupBodyTitleFormat,
              value: profile.formatLabel,
            ),
            if (widget.onResetToRecommended case final reset?)
              CatchTaskRow.action(
                title: l10n.eventSuccessSetupChanged,
                action: CatchRowEndAction(
                  key: const ValueKey('eventSuccessReset'),
                  label: l10n.eventSuccessEventSuccessSetupBodyLabelReset,
                  onPressed: reset,
                ),
              ),
          ],
        ),
        CatchSection(
          children: [
            EventSuccessPlanTextField(
              key: const ValueKey('eventSuccessGoal'),
              label: l10n
                  .eventSuccessEventSuccessSetupBodyTitleYourGoalForTheEvent,
              value: draft.hostGoal,
              neededMessage: l10n
                  .eventSuccessEventSuccessHostSetupTextAddAGoalSoTheLiveGuideKnowsWhatToAimFor,
              lines: 2,
              limits: CatchContractConstraints
                  .eventSuccessPlanDocumentHostGoal
                  .limits,
              onChanged: editable
                  ? (goal) => widget.onChanged(
                      (current) => current.copyWith(hostGoal: goal),
                    )
                  : null,
            ),
            EventSuccessPlanTextField(
              key: const ValueKey('eventSuccessMessage'),
              label:
                  l10n.eventSuccessEventSuccessSetupBodyTitleMessageToAttendees,
              value: widget.attendeePrompt ?? '',
              needed: false,
              help: l10n
                  .eventSuccessEventSuccessSetupBodyTextAttendeesWillSeeText(
                    text: _attendeePromptPreview(
                      profile,
                      widget.attendeePrompt,
                    ),
                  ),
              lines: 2,
              limits: CatchContractConstraints
                  .eventSuccessPlanDocumentAttendeePrompt
                  .limits,
              onChanged: editable ? widget.onAttendeePromptChanged : null,
            ),
          ],
        ),
        CatchSection(
          key: const ValueKey('eventSuccessConversationGraphConsentMode'),
          title: l10n
              .eventSuccessEventSuccessSetupBodyTitleConversationCheckDefaults,
          dividers: CatchSectionPlacement.spaced,
          children: [
            for (final mode in EventSuccessConversationGraphConsentMode.values)
              CatchChoiceTile(
                variant: CatchChoiceTileVariant.row,
                contract: CatchContractConstraints
                    .eventSuccessPlanDocumentConversationGraphConsentMode,
                contractValue: mode.name,
                title: switch (mode) {
                  EventSuccessConversationGraphConsentMode.optIn =>
                    l10n.eventSuccessEventSuccessSetupBodyLabelAskEveryoneToChoose,
                  EventSuccessConversationGraphConsentMode.optOut =>
                    l10n.eventSuccessEventSuccessSetupBodyLabelPreselectAssignedPeople,
                },
                subtitle: switch (mode) {
                  EventSuccessConversationGraphConsentMode.optIn =>
                    l10n.eventSuccessEventSuccessSetupBodyTextAssignedPeopleAppearFirstButNobodyIsSelected,
                  EventSuccessConversationGraphConsentMode.optOut =>
                    l10n.eventSuccessEventSuccessSetupBodyTextAssignedPeopleStartSelectedAndCanBeRemoved,
                },
                selected: mode == draft.conversationGraphConsentMode,
                onTap: editable
                    ? () => widget.onChanged(
                        (current) => current.copyWith(
                          conversationGraphConsentMode: mode,
                        ),
                      )
                    : null,
              ),
          ],
        ),
        if (_customizingTools)
          for (final bucket in _EventSuccessStageBucket.values) ...[
            if (_recommendationsForBucket(liveTools, bucket)
                case final recommendations when recommendations.isNotEmpty)
              EventSuccessStageSection(
                title: _bucketTitle(context, bucket),
                recommendations: recommendations,
                draft: draft,
                editable: editable,
                onChanged: widget.onChanged,
              ),
            if (bucket == _EventSuccessStageBucket.during &&
                showStructureEditor)
              EventSuccessStructureConfigEditor(
                sectionTitle: l10n
                    .eventSuccessEventSuccessSetupBodyTitleHowTheRoomIsGrouped,
                value: draft.structureConfig,
                targetAttendeeCount: widget.targetAttendeeCount,
                enabled: editable,
                onChanged: (value) => widget.onChanged(
                  (current) => current.copyWith(structureConfig: value),
                ),
              ),
          ],
      ],
    );
  }
}

/// The tools for one part of the event, each with its switch, then what those
/// that are on need to know.
class EventSuccessStageSection extends StatelessWidget {
  const EventSuccessStageSection({
    super.key,
    required this.title,
    required this.recommendations,
    required this.draft,
    required this.editable,
    required this.onChanged,
  });

  final String title;
  final List<EventSuccessModuleRecommendation> recommendations;
  final EventSuccessHostDraft draft;
  final bool editable;
  final ValueChanged<EventSuccessHostDraftUpdate> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final questions = EventSuccessModuleCatalog.compatibilityQuestionnaire.id;
    final tools = [
      for (final recommendation in recommendations)
        if (recommendation.module.id != questions) recommendation,
    ];
    bool on(EventSuccessModule module) =>
        draft.isModuleSelected(module.id) &&
        tools.any((tool) => tool.module.id == module.id);
    final switches = on(EventSuccessModuleCatalog.guidedRotations);
    final reveals = on(EventSuccessModuleCatalog.liveReveal);
    final structure = draft.structureConfig;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        if (tools.isNotEmpty)
          CatchSection(
            title: title,
            children: [
              for (final tool in tools)
                CatchSettingRow(
                  key: ValueKey('eventSuccessModule-${tool.module.id}'),
                  title: tool.module.title,
                  contract: CatchContractConstraints
                      .mobileFormStateEventSuccessModuleSelected,
                  support: switch (tool.level) {
                    EventSuccessRecommendationLevel.recommended ||
                    EventSuccessRecommendationLevel.discouraged =>
                      '${tool.level.label} · ${tool.reason}',
                    _ => tool.reason,
                  },
                  value: draft.isModuleSelected(tool.module.id),
                  onChanged: editable
                      ? (selected) => onChanged(
                          (current) => current.withModuleSelection(
                            tool.module.id,
                            selected,
                          ),
                        )
                      : null,
                ),
            ],
          ),
        if (switches || reveals)
          CatchSection(
            children: [
              if (switches)
                CatchChoiceField<int>(
                  key: const ValueKey('eventSuccessRotationConfig'),
                  label: l10n
                      .eventSuccessEventSuccessSetupBodyLabelSwitchPartnersEvery,
                  value: structure.rotationIntervalMinutes ?? 0,
                  options: [
                    for (final (minutes, label) in [
                      (0, l10n.eventSuccessEventSuccessSetupBodyLabelNoTimer),
                      (10, l10n.eventSuccessEventSuccessSetupBodyLabel10Min),
                      (15, l10n.eventSuccessEventSuccessSetupBodyLabel15Min),
                      (20, l10n.eventSuccessEventSuccessSetupBodyLabel20Min),
                      (30, l10n.eventSuccessEventSuccessSetupBodyLabel30Min),
                    ])
                      CatchSelectionMenuItem(value: minutes, label: label),
                  ],
                  onChanged: editable
                      ? (minutes) => _restructure(
                          (current) => current.copyWith(
                            rotationIntervalMinutes: minutes == 0
                                ? null
                                : minutes,
                          ),
                        )
                      : null,
                ),
              if (reveals)
                CatchChoiceField<int>(
                  key: const ValueKey('eventSuccessRevealConfig'),
                  label: l10n
                      .eventSuccessEventSuccessSetupBodyLabelRevealCountdown,
                  value: structure.revealCountdownSeconds,
                  options: [
                    for (final (seconds, label) in [
                      (0, l10n.eventSuccessEventSuccessSetupBodyLabelOff),
                      (5, l10n.eventSuccessEventSuccessSetupBodyLabel5s),
                      (10, l10n.eventSuccessEventSuccessSetupBodyLabel10s),
                      (15, l10n.eventSuccessEventSuccessSetupBodyLabel15s),
                    ])
                      CatchSelectionMenuItem(value: seconds, label: label),
                  ],
                  onChanged: editable
                      ? (seconds) => _restructure(
                          (current) => current.copyWith(
                            revealCountdownSeconds: seconds!,
                          ),
                        )
                      : null,
                ),
            ],
          ),
        if (tools.length < recommendations.length) ...[
          CatchSection(
            key: ValueKey('eventSuccessModule-$questions'),
            kicker: tools.isEmpty ? title : null,
            title: l10n.eventSuccessEventSuccessSetupBodyTextMatchClueQuestions,
            dividers: CatchSectionPlacement.spaced,
            children: [
              for (final mode in _QuestionnaireMode.values)
                CatchChoiceTile(
                  variant: CatchChoiceTileVariant.row,
                  contract: CatchContractConstraints
                      .mobileFormStateEventSuccessQuestionnaireMode,
                  contractValue: mode.name,
                  title: switch (mode) {
                    _QuestionnaireMode.off =>
                      l10n.eventSuccessEventSuccessSetupBodyLabelOff,
                    _QuestionnaireMode.cluesOnly =>
                      l10n.eventSuccessEventSuccessSetupBodyLabelCluesOnly,
                    _QuestionnaireMode.cluesAndPairing =>
                      l10n.eventSuccessEventSuccessSetupBodyLabelCluesSoftPairing,
                  },
                  subtitle: switch (mode) {
                    _QuestionnaireMode.off =>
                      l10n.eventSuccessEventSuccessSetupBodyTextOptionalPromptsAreOff,
                    _QuestionnaireMode.cluesOnly =>
                      l10n.eventSuccessEventSuccessSetupBodyTextAnswersCreateRevealClues,
                    _QuestionnaireMode.cluesAndPairing =>
                      l10n.eventSuccessEventSuccessSetupBodyTextAnswersCreateCluesAndSoftlyGuidePairings,
                  },
                  selected: mode == _questionnaireMode(draft),
                  onTap: editable ? () => _askQuestions(mode) : null,
                ),
            ],
          ),
          if (draft.isModuleSelected(questions))
            EventSuccessQuestionnaireConfigEditor(
              key: const ValueKey('eventSuccessQuestionnaireConfig'),
              value: draft.questionnaireConfig,
              enabled: editable,
              onChanged: (value) => onChanged(
                (current) => current.copyWith(questionnaireConfig: value),
              ),
            ),
        ],
      ],
    );
  }

  void _restructure(
    EventSuccessStructureConfig Function(EventSuccessStructureConfig) change,
  ) => onChanged(
    (current) =>
        current.copyWith(structureConfig: change(current.structureConfig)),
  );

  void _askQuestions(_QuestionnaireMode mode) {
    final active = mode != _QuestionnaireMode.off;
    onChanged(
      (current) => current
          .withModuleSelection(
            EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
            active,
          )
          .copyWith(
            compatibilityAffectsRanking:
                mode == _QuestionnaireMode.cluesAndPairing,
          ),
    );
  }
}

enum _EventSuccessStageBucket { before, arrival, during, after }

List<EventSuccessModuleRecommendation> _recommendationsForBucket(
  List<EventSuccessModuleRecommendation> recommendations,
  _EventSuccessStageBucket bucket,
) => recommendations
    .where(
      (recommendation) => _bucketFor(recommendation.module.stage) == bucket,
    )
    .toList(growable: false);

_EventSuccessStageBucket _bucketFor(EventSuccessStage stage) => switch (stage) {
  EventSuccessStage.before => _EventSuccessStageBucket.before,
  EventSuccessStage.arrival => _EventSuccessStageBucket.arrival,
  EventSuccessStage.opening ||
  EventSuccessStage.activity ||
  EventSuccessStage.mixing ||
  EventSuccessStage.closing => _EventSuccessStageBucket.during,
  EventSuccessStage.after ||
  EventSuccessStage.hostDebrief => _EventSuccessStageBucket.after,
};

String _bucketTitle(BuildContext context, _EventSuccessStageBucket bucket) =>
    switch (bucket) {
      _EventSuccessStageBucket.before =>
        context.l10n.eventSuccessEventSuccessSetupBodyTitleBeforeTheEvent,
      _EventSuccessStageBucket.arrival =>
        context.l10n.eventSuccessEventSuccessSetupBodyTitleWhenPeopleArrive,
      _EventSuccessStageBucket.during =>
        context.l10n.eventSuccessEventSuccessSetupBodyTitleDuringTheEvent,
      _EventSuccessStageBucket.after =>
        context.l10n.eventSuccessEventSuccessSetupBodyTitleAfterTheEvent,
    };

enum _QuestionnaireMode { off, cluesOnly, cluesAndPairing }

_QuestionnaireMode _questionnaireMode(EventSuccessHostDraft draft) {
  if (!draft.isModuleSelected(
    EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
  )) {
    return _QuestionnaireMode.off;
  }
  return draft.compatibilityAffectsRanking
      ? _QuestionnaireMode.cluesAndPairing
      : _QuestionnaireMode.cluesOnly;
}

String _attendeePromptPreview(
  EventSuccessActivityProfile profile,
  String? typed,
) {
  final configured = typed?.trim();
  return configured == null || configured.isEmpty
      ? profile.defaultAttendeePrompt
      : configured;
}
