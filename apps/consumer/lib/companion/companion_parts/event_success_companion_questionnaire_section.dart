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

/// The questions, one at a time: the question on the colored card, its answers
/// and the way on below it.
class CompatibilityQuestionnaireSection extends StatefulWidget {
  const CompatibilityQuestionnaireSection({
    super.key,
    required this.color,
    required this.plan,
    required this.response,
    required this.actionState,
    required this.onSaveAnswers,
  });

  /// The event's color, for the card the question leads on.
  final CatchSurfaceColor color;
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
  // Save sits on the last question, so a section that opens mid-save opens there.
  late int _activeQuestionIndex = widget.actionState.isSaving
      ? EventSuccessCompatibilityQuestionnaire.questionsFor(
              widget.plan.questionnaireConfig,
            ).length -
            1
      : 0;
  bool _fixtureSavePending = false;

  /// A host's own question can have a fifth answer, which takes a list.
  static const _mostButtons = 4;

  bool get _saving => widget.actionState.isSaving || _fixtureSavePending;

  @override
  void didUpdateWidget(covariant CompatibilityQuestionnaireSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.response?.id != widget.response?.id ||
        oldWidget.plan.questionnaireConfig != widget.plan.questionnaireConfig ||
        !listEquals(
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
    final index = _activeQuestionIndex.clamp(0, questions.length - 1).toInt();
    final question = questions[index];
    final last = index == questions.length - 1;
    final given = [
      for (final option in question.options)
        if (_answerIds.contains(option.id)) option.id,
    ].firstOrNull;
    final hasAnswers = _answerIds.isNotEmpty;
    final dirty = !listEquals(_answerIds, _initialAnswerIds);
    final saving = _saving;
    final l10n = context.l10n;
    final error = widget.actionState.error;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CompanionMomentSurface(
          color: widget.color,
          kicker: l10n.companionQuestionProgress(
            question: index + 1,
            total: questions.length,
          ),
          title: question.prompt,
          privacyLine: rankingOn
              ? l10n.eventSuccessEventSuccessCompanionQuestionnaireTextYourAnswersCanShape
              : l10n.eventSuccessEventSuccessCompanionQuestionnaireTextYourAnswersCanShape025884,
        ),
        CompanionStageSurface(
          child: CatchStack(
            gap: CatchStackGap.g16,
            children: [
              AnimatedSwitcher(
                duration: CatchMotion.base,
                switchInCurve: CatchMotion.springCurve,
                switchOutCurve: CatchMotion.easeInCubicCurve,
                child: SizedBox(
                  key: ValueKey(question.id),
                  width: double.infinity,
                  child: question.options.length > _mostButtons
                      ? CatchChoiceField<String>(
                          // The question is the title above.
                          label: l10n.companionQuestionAnswer,
                          placeholder: l10n.companionQuestionChoose,
                          value: given,
                          options: [
                            for (final option in question.options)
                              CatchSelectionMenuItem(
                                value: option.id,
                                label: option.label,
                              ),
                          ],
                          onChanged: (id) {
                            if (id != null) _answer(question, id, last: last);
                          },
                        )
                      : CatchAnswerInput<String>(
                          options: [
                            for (final option in question.options)
                              CatchOption(
                                value: option.id,
                                label: option.label,
                              ),
                          ],
                          value: given,
                          onChanged: (id) => _answer(question, id, last: last),
                          // The answer stands; go on to the next question.
                          onGivenPressed: last
                              ? null
                              : () => _answer(question, given!, last: last),
                        ),
                ),
              ),
              if (error != null)
                CatchLocalizedErrorBanner(
                  error,
                  context: AppErrorContext.event,
                ),
              if (last)
                CatchButton(
                  label: widget.response == null
                      ? l10n.eventSuccessEventSuccessCompanionQuestionnaireLabelSaveClues
                      : l10n.eventSuccessEventSuccessCompanionQuestionnaireLabelUpdateClues,
                  status: saving
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: !hasAnswers || !dirty ? null : _save,
                  fullWidth: true,
                )
              else
                CatchButton(
                  label: l10n.companionQuestionNext,
                  onPressed: () =>
                      setState(() => _activeQuestionIndex = index + 1),
                  fullWidth: true,
                ),
              if (index > 0)
                CatchButton(
                  label: l10n.companionQuestionBack,
                  variant: CatchButtonVariant.quiet,
                  onPressed: () =>
                      setState(() => _activeQuestionIndex = index - 1),
                  fullWidth: true,
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _answer(
    EventSuccessCompatibilityQuestion question,
    String answerId, {
    required bool last,
  }) {
    // What is saved replaces the answers here, so one given now would be lost.
    if (_saving) return;
    setState(() {
      _answerIds = _answersReplacingQuestion(
        question: question,
        answerId: answerId,
      );
      if (!last) _activeQuestionIndex += 1;
    });
  }

  Future<void> _save() async {
    setState(() => _fixtureSavePending = true);
    try {
      // provider-graph: ownership-widget-async-callback:_CompatibilityQuestionnaireSectionState._save:await:widget.onSaveAnswers watch CAT156 -- Existing bounded review signal at _CompatibilityQuestionnaireSectionState._save (await:widget.onSaveAnswers). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await widget.onSaveAnswers(_answerIds);
    } on Object {
      // The notice over the button says why.
    } finally {
      if (mounted) setState(() => _fixtureSavePending = false);
    }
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
}
