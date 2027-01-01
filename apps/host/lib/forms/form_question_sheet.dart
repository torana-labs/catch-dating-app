import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_host_app/forms/form_rules_section.dart';
import 'package:catch_host_app/forms/host_form_copy.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens a question's settings over the question builder. The sheet reads
/// the live draft, so an undo or a move shows at once, and closes itself
/// when the question is removed.
Future<void> showHostFormQuestionSheet(
  BuildContext context, {
  required String organizerId,
  required String formId,
  required String questionId,
}) => showCatchBottomSheet<void>(
  context: context,
  builder: (sheetContext) => Consumer(
    builder: (sheetContext, ref, _) {
      final provider = hostFormEditorControllerProvider(organizerId, formId);
      final definition = catchAsyncStateFromAsyncValue(
        ref.watch(provider),
      ).value?.editor.definition;
      final place = definition == null
          ? null
          : hostFormQuestionPlace(definition, questionId);
      if (definition == null || place == null) {
        return const SizedBox.shrink();
      }
      return HostFormQuestionSheet(
        definition: definition,
        sectionIndex: place.$1,
        questionIndex: place.$2,
        editor: ref.read(provider.notifier),
        onRemoved: () => Navigator.of(sheetContext).pop(),
      );
    },
  ),
);

/// Where the question with [questionId] sits: its section and its place in
/// that section; null when the draft no longer has it.
(int, int)? hostFormQuestionPlace(
  HostFormDefinition definition,
  String questionId,
) {
  for (final (sectionIndex, section) in definition.sections.indexed) {
    final questionIndex = section.questions.indexWhere(
      (question) => question.questionId == questionId,
    );
    if (questionIndex >= 0) return (sectionIndex, questionIndex);
  }
  return null;
}

enum _QuestionField { label, helpText, option }

/// The limits of a question's fields, by their names in its sheet.
final hostFormQuestionLimits = <Object, CatchFieldLimits>{
  _QuestionField.label: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsLabel
      .limits,
  _QuestionField.helpText: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsHelpText
      .limits
      .whenGiven,
  _QuestionField.option: CatchContractConstraints
      .organizerFormDraftDocumentDefinitionSectionsItemsQuestionsItemsOptionsItemsLabel
      .limits,
};

/// Everything about one question: its wording, answer type and help, its
/// choices, what it asks of a guest, its place, its answer rules, and where
/// the answer goes, how it is classified, prefilled and shown to the host.
/// Each change goes straight to the draft through [editor].
class HostFormQuestionSheet extends StatelessWidget {
  const HostFormQuestionSheet({
    super.key,
    required this.definition,
    required this.sectionIndex,
    required this.questionIndex,
    required this.editor,
    required this.onRemoved,
  });

  final HostFormDefinition definition;
  final int sectionIndex;
  final int questionIndex;
  final HostFormEditorController editor;

  /// Called after Remove question takes the question out of the draft.
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sections = definition.sections;
    final section = sections[sectionIndex];
    final question = section.questions[questionIndex];
    final id = question.questionId;
    void update({
      HostFormQuestionKind? kind,
      String? helpText,
      bool clearHelpText = false,
      String? canonicalFieldId,
      bool clearCanonicalField = false,
      HostFormAnswerDestination? answerDestination,
      bool? eventProfileAudience,
      HostFormPrivacyClass? privacyClass,
      HostFormPrefillPolicy? prefillPolicy,
      HostFormPresentation? hostPresentation,
      bool? usedForGrouping,
      bool? allowsOther,
    }) => editor.updateQuestion(
      sectionIndex,
      questionIndex,
      kind: kind,
      helpText: helpText,
      clearHelpText: clearHelpText,
      canonicalFieldId: canonicalFieldId,
      clearCanonicalField: clearCanonicalField,
      answerDestination: answerDestination,
      eventProfileAudience: eventProfileAudience,
      privacyClass: privacyClass,
      prefillPolicy: prefillPolicy,
      hostPresentation: hostPresentation,
      usedForGrouping: usedForGrouping,
      allowsOther: allowsOther,
    );
    // A person field another question already fills is not offered again.
    final personFields = [
      '',
      for (final field in question.availablePersonFieldIds)
        if (field == question.canonicalFieldId ||
            !sections.any(
              (other) => other.questions.any(
                (candidate) =>
                    candidate.questionId != id &&
                    candidate.canonicalFieldId == field,
              ),
            ))
          field,
    ];
    final label = question.label.trim();
    return CatchFormScope(
      limits: hostFormQuestionLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: ValueKey<String>('host-form-question-label-$id'),
                field: _QuestionField.label,
                label: l10n.hostFormsQuestionWording,
                value: question.label,
                error: hostFormMissing(l10n, question.label),
                onChanged: (value) => editor.updateQuestion(
                  sectionIndex,
                  questionIndex,
                  label: value,
                ),
              ),
              CatchChoiceField<HostFormQuestionKind>(
                key: ValueKey<String>('host-form-question-kind-$id'),
                label: l10n.hostFormQuestionType,
                value: question.kind,
                options: [
                  for (final value in HostFormQuestionKind.values)
                    CatchSelectionMenuItem(
                      value: value,
                      label: hostFormQuestionKindText(l10n, value),
                    ),
                ],
                onChanged: (value) => update(kind: value),
              ),
              CatchTextField.paragraph(
                key: ValueKey<String>('host-form-question-help-$id'),
                field: _QuestionField.helpText,
                label: l10n.hostFormQuestionHelpLabel,
                value: question.helpText ?? '',
                optional: true,
                lines: 2,
                onChanged: (value) => update(
                  helpText: value,
                  clearHelpText: value.trim().isEmpty,
                ),
              ),
            ],
          ),
          if (question.options.isNotEmpty)
            CatchSection(
              title: l10n.hostFormsQuestionsAddChoices,
              action: CatchSectionAction(
                label: l10n.hostFormsQuestionAddChoice,
                onPressed: () => editor.addOption(sectionIndex, questionIndex),
              ),
              children: [
                for (final (index, option) in question.options.indexed)
                  HostFormChoiceField(
                    key: ValueKey<String>(
                      'host-form-choice-${option.optionId}',
                    ),
                    optionId: option.optionId,
                    number: index + 1,
                    value: option.label,
                    onChanged: (value) => editor.updateOption(
                      sectionIndex,
                      questionIndex,
                      index,
                      label: value,
                    ),
                    onRemove: question.canRemoveOption
                        ? () => editor.removeOption(
                            sectionIndex,
                            questionIndex,
                            index,
                          )
                        : null,
                  ),
              ],
            ),
          CatchSection(
            children: [
              CatchSettingRow(
                key: ValueKey<String>('host-form-question-required-$id'),
                title: l10n.hostFormsQuestionRequired,
                value: question.required,
                contractExemption:
                    'Whether an answer is needed is saved with the form draft.',
                onChanged: (value) => editor.updateQuestion(
                  sectionIndex,
                  questionIndex,
                  required: value,
                ),
              ),
              if (question.canOfferOther)
                CatchSettingRow(
                  key: ValueKey<String>('host-form-question-other-$id'),
                  title: l10n.hostFormAllowOther,
                  support: l10n.hostFormAllowOtherHelp,
                  value: question.allowsOther,
                  contractExemption:
                      'A plain yes or no the server checks against the '
                      'question type before publishing.',
                  onChanged: (value) => update(allowsOther: value),
                ),
              if (question.canUseForGrouping)
                CatchSettingRow(
                  key: ValueKey<String>('host-form-question-groups-$id'),
                  title: l10n.hostFormUseForGroups,
                  support: question.groupingNeedsOwnYes
                      ? l10n.hostFormUseForGroupsOwnYesHelp
                      : l10n.hostFormUseForGroupsHelp,
                  value: question.usedForGrouping,
                  contractExemption:
                      'A plain yes or no the server checks against the '
                      'question type before publishing.',
                  onChanged: (value) => update(usedForGrouping: value),
                ),
              if (question.answerDestination ==
                      HostFormAnswerDestination.organizerCard &&
                  question.kind != HostFormQuestionKind.file)
                CatchSettingRow(
                  key: ValueKey<String>('host-form-question-members-$id'),
                  title: l10n.eventProfileQuestionAudience,
                  value: question.proposesEventProfile,
                  contractExemption:
                      'Optional event audience requires a verified profile '
                      'policy and a later attendee sharing receipt.',
                  onChanged: (value) => update(eventProfileAudience: value),
                ),
            ],
          ),
          if (sections.length > 1 || section.questions.length > 1)
            CatchSection(
              title: l10n.hostFormsQuestionPlace,
              dividers: CatchSectionPlacement.none,
              children: [
                if (sections.length > 1)
                  CatchChoiceField<int>(
                    key: ValueKey<String>('host-form-question-section-$id'),
                    label: l10n.hostFormMoveToSection,
                    value: sectionIndex,
                    options: [
                      for (final (index, section) in sections.indexed)
                        CatchSelectionMenuItem(
                          value: index,
                          label: hostFormSectionTitle(
                            l10n,
                            section.title,
                            index,
                          ),
                        ),
                    ],
                    onChanged: (target) => editor.moveQuestionToSection(
                      questionId: id,
                      targetSectionIndex: target!,
                    ),
                  ),
                CatchStack(
                  direction: CatchStackDirection.row,
                  equal: true,
                  children: [
                    CatchButton(
                      key: ValueKey<String>('host-form-question-up-$id'),
                      label: l10n.hostFormMoveUp,
                      variant: CatchButtonVariant.secondary,
                      fullWidth: true,
                      onPressed: questionIndex == 0
                          ? null
                          : () => editor.moveQuestion(
                              sectionIndex,
                              questionIndex,
                              -1,
                            ),
                    ),
                    CatchButton(
                      key: ValueKey<String>('host-form-question-down-$id'),
                      label: l10n.hostFormMoveDown,
                      variant: CatchButtonVariant.secondary,
                      fullWidth: true,
                      onPressed: questionIndex == section.questions.length - 1
                          ? null
                          : () => editor.moveQuestion(
                              sectionIndex,
                              questionIndex,
                              1,
                            ),
                    ),
                  ],
                ),
              ],
            ),
          HostFormRulesSection(
            question: question,
            onChanged: (validation) => editor.updateQuestion(
              sectionIndex,
              questionIndex,
              validation: validation,
            ),
          ),
          CatchSection(
            title: l10n.hostFormAdvancedQuestionSettings,
            children: [
              if (question.availablePersonFieldIds.isNotEmpty)
                CatchChoiceField<String>(
                  key: ValueKey<String>('host-form-question-person-$id'),
                  label: l10n.hostFormPersonField,
                  help: l10n.hostFormPersonFieldHelp,
                  value: question.canonicalFieldId ?? '',
                  options: [
                    for (final field in personFields)
                      CatchSelectionMenuItem(
                        value: field,
                        label: l10n.hostFormPersonFieldName(field: field),
                      ),
                  ],
                  onChanged: (field) => update(
                    canonicalFieldId: field!.isEmpty ? null : field,
                    clearCanonicalField: field.isEmpty,
                  ),
                ),
              CatchChoiceField<HostFormAnswerDestination>(
                key: ValueKey<String>('host-form-question-destination-$id'),
                label: l10n.hostFormAnswerDestinationLabel,
                help: switch (question.answerDestination) {
                  HostFormAnswerDestination.organizerOnly =>
                    l10n.hostFormAnswerOrganizerOnlyHelp,
                  HostFormAnswerDestination.catchProfile =>
                    l10n.hostFormAnswerCatchProfileHelp,
                  HostFormAnswerDestination.organizerCard =>
                    l10n.hostFormAnswerOrganizerCardHelp,
                },
                value: question.answerDestination,
                options: [
                  for (final value in {
                    ...question.availableAnswerDestinations,
                    question.answerDestination,
                  })
                    CatchSelectionMenuItem(
                      value: value,
                      label: switch (value) {
                        HostFormAnswerDestination.organizerOnly =>
                          l10n.hostFormAnswerOrganizerOnly,
                        HostFormAnswerDestination.catchProfile =>
                          l10n.hostFormAnswerCatchProfile,
                        HostFormAnswerDestination.organizerCard =>
                          l10n.hostFormAnswerOrganizerCard,
                      },
                    ),
                ],
                onChanged: (value) => update(answerDestination: value),
              ),
              CatchChoiceField<HostFormPrivacyClass>(
                key: ValueKey<String>('host-form-question-privacy-$id'),
                label: l10n.hostFormPrivacyLabel,
                value: question.privacyClass,
                options: [
                  for (final value in HostFormPrivacyClass.values)
                    CatchSelectionMenuItem(
                      value: value,
                      label: hostFormPrivacyLabel(context, value),
                    ),
                ],
                onChanged: (value) => update(privacyClass: value),
              ),
              CatchChoiceField<HostFormPrefillPolicy>(
                key: ValueKey<String>('host-form-question-prefill-$id'),
                label: l10n.hostFormPrefillLabel,
                value: question.prefillPolicy,
                options: [
                  for (final value in HostFormPrefillPolicy.values)
                    CatchSelectionMenuItem(
                      value: value,
                      label: hostFormPrefillLabel(context, value),
                    ),
                ],
                onChanged: (value) => update(prefillPolicy: value),
              ),
              CatchChoiceField<HostFormPresentation>(
                key: ValueKey<String>('host-form-question-presentation-$id'),
                label: l10n.hostFormPresentationLabel,
                value: question.hostPresentation,
                options: [
                  for (final value in HostFormPresentation.values)
                    CatchSelectionMenuItem(
                      value: value,
                      label: hostFormPresentationLabel(context, value),
                    ),
                ],
                onChanged: (value) => update(hostPresentation: value),
              ),
            ],
          ),
          CatchSection(
            children: [
              CatchLinkRow(
                key: ValueKey<String>('host-form-question-remove-$id'),
                title: l10n.hostFormRemoveQuestion,
                destructive: true,
                onTap: () {
                  editor.removeQuestion(sectionIndex, questionIndex);
                  onRemoved();
                },
              ),
            ],
          ),
        ],
        title: label.isEmpty ? l10n.hostFormsQuestionUntitled : label,
        subtitle: hostFormQuestionKindText(l10n, question.kind),
        secondary: CatchDockAction(
          label: l10n.coreCatchFieldLabelDone,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}

/// One choice's wording, with a cross that takes the choice out.
class HostFormChoiceField extends StatelessWidget with CatchOutlinedField {
  const HostFormChoiceField({
    super.key,
    required this.optionId,
    required this.number,
    required this.value,
    required this.onChanged,
    required this.onRemove,
  });

  final String optionId;

  /// Its place among the choices, from 1.
  final int number;
  final String value;
  final ValueChanged<String> onChanged;

  /// Null while too few choices are left to take one out.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: CatchTextField(
            key: ValueKey<String>('host-form-option-$optionId'),
            field: _QuestionField.option,
            label: l10n.hostFormsQuestionChoice(number: number),
            value: value,
            error: hostFormMissing(l10n, value),
            onChanged: onChanged,
          ),
        ),
        if (onRemove != null)
          CatchIconAction(
            key: ValueKey<String>('host-form-option-remove-$optionId'),
            variant: CatchIconActionVariant.plain,
            tooltip: l10n.hostFormsQuestionRemoveChoice(
              choice: hostFormChoiceLabel(l10n, value, number - 1),
            ),
            onPressed: onRemove,
            child: CatchIcon(CatchIcons.close),
          ),
      ],
    );
  }
}

/// A section's title, or "Section 2" while it has none.
String hostFormSectionTitle(AppLocalizations l10n, String title, int index) =>
    title.trim().isEmpty
    ? l10n.hostFormSectionNumber(number: index + 1)
    : title.trim();
