import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_host_app/live/assistance/event_success_plan_text_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

const _customQuestionSetId = '__custom__';

/// The questions guests answer: a ready set to read, or the host's own to write.
class EventSuccessQuestionnaireConfigEditor extends StatefulWidget {
  const EventSuccessQuestionnaireConfigEditor({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final EventSuccessQuestionnaireConfig value;
  final ValueChanged<EventSuccessQuestionnaireConfig> onChanged;
  final bool enabled;

  @override
  State<EventSuccessQuestionnaireConfigEditor> createState() =>
      _EventSuccessQuestionnaireConfigEditorState();
}

class _EventSuccessQuestionnaireConfigEditorState
    extends State<EventSuccessQuestionnaireConfigEditor> {
  /// The host's own questions, kept while they look at another set.
  EventSuccessQuestionnaireConfig _own =
      const EventSuccessQuestionnaireConfig.customTemplate();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = widget.value;
    if (value.usesCustom) _own = value;
    final selected = value.usesCustom ? _customQuestionSetId : value.templateId;
    final questions = value.pack.questions;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n
              .eventSuccessEventSuccessQuestionnaireConfigEditorTextQuestionSet,
          note: l10n
              .eventSuccessEventSuccessQuestionnaireConfigEditorLabelLengthQuestions(
                length: questions.length,
              ),
          dividers: CatchSectionPlacement.spaced,
          children: [
            for (final (id, title, subtitle) in [
              for (final template
                  in EventSuccessQuestionnairePackLibrary.allTemplates)
                (template.id, template.title, template.subtitle),
              (
                _customQuestionSetId,
                l10n.eventSuccessEventSuccessQuestionnaireConfigEditorLabelCustom,
                EventSuccessQuestionnairePackLibrary.resolve(
                  const EventSuccessQuestionnaireConfig.customTemplate(),
                ).subtitle,
              ),
            ])
              CatchChoiceTile(
                key: ValueKey('questionnaire-set-$id'),
                variant: CatchChoiceTileVariant.row,
                contract: CatchContractConstraints
                    .eventSuccessPlanDocumentQuestionnaireConfigTemplateId,
                contractValue: id,
                title: title,
                subtitle: subtitle,
                selected: id == selected,
                onTap: widget.enabled
                    ? () => widget.onChanged(
                        id == _customQuestionSetId
                            ? _own
                            : EventSuccessQuestionnaireConfig(templateId: id),
                      )
                    : null,
              ),
          ],
        ),
        if (value.usesCustom)
          CustomQuestionnaireSection(
            value: value,
            enabled: widget.enabled,
            onChanged: widget.onChanged,
          )
        else
          CatchSection(
            children: [
              for (final question in questions)
                CatchFactRow(
                  key: ValueKey('questionnaire-pack-preview-${question.id}'),
                  label: question.prompt,
                  value: question.options
                      .map((option) => option.label)
                      .join(' · '),
                ),
            ],
          ),
      ],
    );
  }
}

/// The host's own questions, each with its answers, as fields that change the
/// set while they are typed in.
class CustomQuestionnaireSection extends StatelessWidget {
  const CustomQuestionnaireSection({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  static const _most = 8;

  final EventSuccessQuestionnaireConfig value;
  final bool enabled;
  final ValueChanged<EventSuccessQuestionnaireConfig> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final questions = value.customQuestions;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title:
              l10n.eventSuccessEventSuccessQuestionnaireConfigEditorLabelCustom,
          action: enabled
              ? CatchSectionAction(
                  label: l10n
                      .eventSuccessEventSuccessQuestionnaireConfigEditorLabelReset,
                  onPressed: () {
                    // A name just emptied comes back with the rest.
                    FocusManager.instance.primaryFocus?.unfocus();
                    onChanged(
                      const EventSuccessQuestionnaireConfig.customTemplate(),
                    );
                  },
                )
              : null,
          children: [
            EventSuccessPlanTextField(
              key: const ValueKey('custom-questionnaire-title'),
              label: l10n
                  .eventSuccessEventSuccessQuestionnaireConfigEditorTitleCustomQuestionSetName,
              value: value.customTitle ?? value.pack.title,
              limits: CatchContractConstraints
                  .eventSuccessPlanDocumentQuestionnaireConfigCustomTitle
                  .limits,
              onChanged: enabled
                  ? (title) => onChanged(value.copyWith(customTitle: title))
                  : null,
            ),
          ],
        ),
        for (final (index, question) in questions.indexed)
          CatchSection(
            key: ValueKey('custom-question-${question.id}'),
            title: l10n
                .eventSuccessEventSuccessQuestionnaireConfigEditorTextQuestionValue1(
                  value1: index + 1,
                ),
            action: enabled && questions.length > 1
                ? CatchSectionAction(
                    label: l10n
                        .eventSuccessEventSuccessQuestionnaireConfigEditorMessageRemoveQuestion,
                    onPressed: () =>
                        _setQuestions([...questions]..removeAt(index)),
                  )
                : null,
            children: [
              EventSuccessPlanTextField(
                key: ValueKey(
                  'custom-questionnaire-question-${question.id}-prompt',
                ),
                label: l10n.eventSuccessQuestionnaireQuestion,
                value: question.prompt,
                lines: 2,
                limits: CatchContractConstraints
                    .eventSuccessPlanDocumentQuestionnaireConfigCustomQuestionsItemsPrompt
                    .limits,
                onChanged: enabled
                    ? (prompt) =>
                          _setQuestion(index, question.copyWith(prompt: prompt))
                    : null,
              ),
              for (final (place, option) in question.options.indexed)
                EventSuccessPlanTextField(
                  key: ValueKey(
                    'custom-questionnaire-question-${question.id}-option-${option.id}',
                  ),
                  label: l10n
                      .eventSuccessEventSuccessQuestionnaireConfigEditorTitleOptionValue1(
                        value1: place + 1,
                      ),
                  value: option.label,
                  limits: CatchContractConstraints
                      .eventSuccessPlanDocumentQuestionnaireConfigCustomQuestionsItemsOptionsItemsLabel
                      .limits,
                  onChanged: enabled
                      ? (label) => _setQuestion(
                          index,
                          question.copyWith(
                            options: [
                              for (final other in question.options)
                                other.id == option.id
                                    ? other.copyWith(label: label)
                                    : other,
                            ],
                          ),
                        )
                      : null,
                ),
            ],
          ),
        if (enabled && questions.length < _most)
          CatchSection(
            dividers: CatchSectionPlacement.spaced,
            children: [
              CatchChoiceTile(
                key: const ValueKey('custom-question-add'),
                variant: CatchChoiceTileVariant.add,
                contractExemption: 'Adds a question; its words are saved.',
                title: l10n
                    .eventSuccessEventSuccessQuestionnaireConfigEditorLabelAddQuestion,
                onTap: () => _setQuestions([
                  ...questions,
                  _blankQuestion(questions, l10n),
                ]),
              ),
            ],
          ),
      ],
    );
  }

  void _setQuestion(int index, EventSuccessCompatibilityQuestion question) =>
      _setQuestions([...value.customQuestions]..[index] = question);

  void _setQuestions(List<EventSuccessCompatibilityQuestion> questions) =>
      onChanged(value.copyWith(customQuestions: questions));
}

EventSuccessCompatibilityQuestion _blankQuestion(
  List<EventSuccessCompatibilityQuestion> questions,
  AppLocalizations l10n,
) {
  final usedIds = questions.map((question) => question.id).toSet();
  var questionNumber = 1;
  while (usedIds.contains('custom_question_$questionNumber')) {
    questionNumber++;
  }
  return EventSuccessCompatibilityQuestion(
    id: 'custom_question_$questionNumber',
    prompt: l10n
        .eventSuccessEventSuccessQuestionnaireConfigEditorPromptCustomQuestionQuestionnumber(
          questionNumber: questionNumber,
        ),
    options: [
      EventSuccessCompatibilityOption(
        id: 'custom_question_${questionNumber}_option_1',
        label:
            l10n.eventSuccessEventSuccessQuestionnaireConfigEditorLabelOption1,
      ),
      EventSuccessCompatibilityOption(
        id: 'custom_question_${questionNumber}_option_2',
        label:
            l10n.eventSuccessEventSuccessQuestionnaireConfigEditorLabelOption2,
      ),
      EventSuccessCompatibilityOption(
        id: 'custom_question_${questionNumber}_option_3',
        label:
            l10n.eventSuccessEventSuccessQuestionnaireConfigEditorLabelOption3,
      ),
    ],
  );
}
