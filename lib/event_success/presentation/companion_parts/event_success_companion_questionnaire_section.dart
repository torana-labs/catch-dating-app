part of '../event_success_companion_screen.dart';

@immutable
class CompatibilityQuestionnaireActionState {
  const CompatibilityQuestionnaireActionState({
    this.isSaving = false,
    this.error,
  });

  final bool isSaving;
  final Object? error;
}

class CompatibilityQuestionnaireSection extends StatefulWidget {
  const CompatibilityQuestionnaireSection({
    super.key,
    required this.event,
    required this.plan,
    required this.response,
    required this.actionState,
    required this.onSaveAnswers,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessCompatibilityResponse? response;
  final CompatibilityQuestionnaireActionState actionState;
  final Future<void> Function(List<String> answerIds) onSaveAnswers;

  @override
  State<CompatibilityQuestionnaireSection> createState() =>
      _CompatibilityQuestionnaireSectionState();
}

class _CompatibilityQuestionnaireSectionState
    extends State<CompatibilityQuestionnaireSection> {
  late List<String> _answerIds = _initialAnswerIds;
  int _activeQuestionIndex = 0;
  bool _fixtureSavePending = false;

  @override
  void didUpdateWidget(covariant CompatibilityQuestionnaireSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.response?.id != widget.response?.id ||
        oldWidget.plan.questionnaireConfig != widget.plan.questionnaireConfig ||
        !_sameAnswers(
          oldWidget.response?.answerIds,
          widget.response?.answerIds,
        )) {
      _answerIds = _initialAnswerIds;
      _activeQuestionIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rankingOn = widget.plan.compatibilityAffectsRanking;
    final questions = EventSuccessCompatibilityQuestionnaire.questionsFor(
      widget.plan.questionnaireConfig,
    );
    final activeQuestion =
        questions[_activeQuestionIndex.clamp(0, questions.length - 1).toInt()];
    final answeredQuestionCount = questions
        .where((question) => _answerForQuestion(question) != null)
        .length;
    final hasAnswers = _answerIds.isNotEmpty;
    final dirty = !_sameAnswers(_answerIds, widget.response?.answerIds);
    final saving = widget.actionState.isSaving || _fixtureSavePending;
    final l10n = context.l10n;
    final error = widget.actionState.error;
    return CompanionStageSurface(
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                l10n.eventSuccessEventSuccessCompanionQuestionnaireTextAFewQuickQuestions,
                variant: CatchTextVariant.displaySm,
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                wrap: true,
                gap: CatchStackGap.g8,
                align: CatchStackAlign.center,
                children: [
                  CatchPrivacyBadge(
                    copy: catchPrivacyBadgeCopy(l10n),
                    variant: CatchPrivacyBadgeVariant.catchPrivate,
                  ),
                  CatchBadge(
                    label: rankingOn
                        ? l10n.eventSuccessEventSuccessCompanionQuestionnaireLabelCanGuidePairings
                        : l10n.eventSuccessEventSuccessCompanionQuestionnaireLabelCluesOnly,
                    tone: rankingOn
                        ? CatchBadgeTone.success
                        : CatchBadgeTone.neutral,
                    icon: rankingOn ? CatchIcons.magic : CatchIcons.tip,
                  ),
                  if (widget.response != null)
                    CatchBadge(
                      label: l10n
                          .eventSuccessEventSuccessCompanionQuestionnaireLabelSaved,
                      tone: CatchBadgeTone.success,
                      icon: CatchIcons.check,
                    ),
                ],
              ),
              CatchText(
                rankingOn
                    ? l10n.eventSuccessEventSuccessCompanionQuestionnaireTextYourAnswersCanShape
                    : l10n.eventSuccessEventSuccessCompanionQuestionnaireTextYourAnswersCanShape025884,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          QuestionProgressRail(
            activeIndex: _activeQuestionIndex,
            answeredCount: answeredQuestionCount,
            questionCount: questions.length,
            onSelect: (index) => setState(() => _activeQuestionIndex = index),
          ),
          if ((widget.event.checkedInCount ?? 0) > 0)
            CompanionOthersInRoomText(
              checkedInCount: widget.event.checkedInCount ?? 0,
            ),
          AnimatedSwitcher(
            duration: CatchMotion.base,
            switchInCurve: CatchMotion.springCurve,
            switchOutCurve: CatchMotion.easeInCubicCurve,
            child: KeyedSubtree(
              key: ValueKey(activeQuestion.id),
              child: CatchStack(
                children: [
                  CatchText(
                    activeQuestion.prompt,
                    variant: CatchTextVariant.titleBar,
                  ),
                  CatchStack(
                    direction: CatchStackDirection.row,
                    wrap: true,
                    gap: CatchStackGap.g8,
                    children: [
                      for (final option in activeQuestion.options)
                        CompanionBouncyChip(
                          label: option.label,
                          active: _answerIds.contains(option.id),
                          onTap: () => setState(() {
                            _answerIds = _answersReplacingQuestion(
                              question: activeQuestion,
                              answerId: option.id,
                            );
                            if (_activeQuestionIndex < questions.length - 1) {
                              _activeQuestionIndex++;
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (error != null)
            CatchText(
              appErrorMessage(
                error,
                l10n: l10n,
                context: AppErrorContext.event,
              ),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.danger,
            ),
          CatchButton(
            label: widget.response == null
                ? l10n.eventSuccessEventSuccessCompanionQuestionnaireLabelSaveClues
                : l10n.eventSuccessEventSuccessCompanionQuestionnaireLabelUpdateClues,
            status: (saving)
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: !hasAnswers || !dirty || saving
                ? null
                : () async {
                    setState(() => _fixtureSavePending = true);
                    try {
                      // provider-graph: ownership-widget-async-callback:_CompatibilityQuestionnaireSectionState.build:await:widget.onSaveAnswers watch CAT156 -- Existing bounded review signal at _CompatibilityQuestionnaireSectionState.build (await:widget.onSaveAnswers). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
                      await widget.onSaveAnswers(_answerIds);
                    } finally {
                      if (mounted) {
                        setState(() => _fixtureSavePending = false);
                      }
                    }
                  },
            fullWidth: true,
          ),
        ],
      ),
    );
  }

  List<String> get _initialAnswerIds =>
      EventSuccessCompatibilityQuestionnaire.normalizedAnswerIds(
        widget.response?.answerIds ?? const [],
        config: widget.plan.questionnaireConfig,
      );

  List<String> _answersReplacingQuestion({
    required EventSuccessCompatibilityQuestion question,
    required String answerId,
  }) {
    final optionIds = question.options.map((option) => option.id).toSet();
    final next = _answerIds
        .where((existing) => !optionIds.contains(existing))
        .toList();
    next.add(answerId);
    return EventSuccessCompatibilityQuestionnaire.normalizedAnswerIds(
      next,
      config: widget.plan.questionnaireConfig,
    );
  }

  String? _answerForQuestion(EventSuccessCompatibilityQuestion question) {
    final optionIds = question.options.map((option) => option.id).toSet();
    for (final answerId in _answerIds) {
      if (optionIds.contains(answerId)) return answerId;
    }
    return null;
  }
}

class QuestionProgressRail extends StatelessWidget {
  const QuestionProgressRail({
    super.key,
    required this.activeIndex,
    required this.answeredCount,
    required this.questionCount,
    required this.onSelect,
  });

  final int activeIndex;
  final int answeredCount;
  final int questionCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchMeter(
          value: answeredCount.clamp(0, math.max(1, questionCount)),
          max: math.max(1, questionCount),
          label: l10n
              .eventSuccessEventSuccessCompanionQuestionnaireTextAFewQuickQuestions,
          color: CatchMeterColor.format,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          wrap: true,
          gap: CatchStackGap.g4,
          children: [
            for (var index = 0; index < questionCount; index++)
              CatchTooltip(
                message: l10n
                    .eventSuccessEventSuccessCompanionQuestionnaireMessageQuestionValue1(
                      value1: index + 1,
                    ),
                child: CatchChip.choice(
                  label: l10n
                      .eventSuccessEventSuccessCompanionQuestionnaireTextValue1(
                        value1: index + 1,
                      ),
                  selected: index == activeIndex,
                  mode: CatchChipMode.single,
                  size: CatchChipSize.sm,
                  semanticsLabel: l10n
                      .eventSuccessEventSuccessCompanionQuestionnaireSemanticlabelQuestionValue1(
                        value1: index + 1,
                      ),
                  onPressed: () => onSelect(index),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
