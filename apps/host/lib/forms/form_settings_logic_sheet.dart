import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_logic.dart';
import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/domain/forms/host_form_section.dart';
import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/host_form_copy.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Opens Add a rule: when one answer matches, show or hide a question or
/// a section, or skip ahead to a later section. Save adds the rule to the
/// draft through [editor]; nothing is added when the form has no
/// questions.
Future<void> showHostFormLogicRuleSheet(
  BuildContext context, {
  required HostFormDefinition definition,
  required HostFormEditorController editor,
}) async {
  final questions = [
    for (final section in definition.sections) ...section.questions,
  ];
  if (questions.isEmpty) return;
  await showCatchBottomSheet<void>(
    context: context,
    builder: (sheetContext) => HostFormLogicRuleSheet(
      definition: definition,
      onSave: (rule) {
        editor.addLogicRule(
          questionId: rule.questionId,
          operator: rule.operator,
          expectedValues: rule.expectedValues,
          action: rule.action,
          targetQuestionId: rule.targetQuestionId,
          targetSectionId: rule.targetSectionId,
        );
        Navigator.of(sheetContext).pop();
      },
    ),
  );
}

/// A logic rule the host has finished drafting.
typedef HostFormLogicRuleDraft = ({
  String questionId,
  HostFormLogicOperator operator,
  List<Object?> expectedValues,
  HostFormLogicAction action,
  String? targetQuestionId,
  String? targetSectionId,
});

/// The rule builder: the question it watches, how it compares, the answer
/// it compares with, what it does and what it does it to.
class HostFormLogicRuleSheet extends StatefulWidget {
  const HostFormLogicRuleSheet({
    super.key,
    required this.definition,
    required this.onSave,
  });

  final HostFormDefinition definition;
  final ValueChanged<HostFormLogicRuleDraft> onSave;

  @override
  State<HostFormLogicRuleSheet> createState() => _HostFormLogicRuleSheetState();
}

class _HostFormLogicRuleSheetState extends State<HostFormLogicRuleSheet> {
  late final List<HostFormQuestion> _questions = [
    for (final section in widget.definition.sections) ...section.questions,
  ];
  late String _sourceId = _questions.first.questionId;
  HostFormLogicOperator _operator = HostFormLogicOperator.equals;
  HostFormLogicAction _action = HostFormLogicAction.showQuestion;
  String _expectedText = '';
  num? _expectedNumber;
  String? _expectedChoice;
  late String? _targetQuestionId = _questions.length > 1
      ? _questions[1].questionId
      : null;
  late String? _targetSectionId =
      widget.definition.sections.firstOrNull?.sectionId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sections = widget.definition.sections;
    final source = _questions.firstWhere(
      (question) => question.questionId == _sourceId,
    );
    final operators = hostFormLogicOperatorsFor(source.kind);
    final operator = operators.contains(_operator)
        ? _operator
        : operators.first;
    final needsValue =
        operator != HostFormLogicOperator.answered &&
        operator != HostFormLogicOperator.notAnswered;
    final choiceValues = switch (source.kind) {
      HostFormQuestionKind.singleChoice || HostFormQuestionKind.multiChoice => [
        for (final option in source.options) option.value,
      ],
      HostFormQuestionKind.boolean => const ['true', 'false'],
      _ => const <String>[],
    };
    final expectedChoice = choiceValues.contains(_expectedChoice)
        ? _expectedChoice
        : choiceValues.firstOrNull;
    final targetQuestions = [
      for (final question in _questions)
        if (question.questionId != _sourceId) question,
    ];
    final targetQuestionId =
        targetQuestions.any((q) => q.questionId == _targetQuestionId)
        ? _targetQuestionId
        : targetQuestions.firstOrNull?.questionId;
    final sourceSectionIndex = sections.indexWhere(
      (section) => section.questions.any((q) => q.questionId == _sourceId),
    );
    final targetSections = <HostFormSection>[
      for (final (index, section) in sections.indexed)
        if (_action != HostFormLogicAction.routeToSection ||
            index > sourceSectionIndex)
          section,
    ];
    final targetSectionId =
        targetSections.any((s) => s.sectionId == _targetSectionId)
        ? _targetSectionId
        : targetSections.firstOrNull?.sectionId;
    final questionAction =
        _action == HostFormLogicAction.showQuestion ||
        _action == HostFormLogicAction.hideQuestion;
    final sectionAction =
        _action == HostFormLogicAction.showSection ||
        _action == HostFormLogicAction.hideSection ||
        _action == HostFormLogicAction.routeToSection;
    final expectedValues = !needsValue
        ? const <Object?>[]
        : source.kind == HostFormQuestionKind.boolean
        ? <Object?>[expectedChoice == 'true']
        : source.kind == HostFormQuestionKind.number
        ? <Object?>[_expectedNumber]
        : choiceValues.isNotEmpty
        ? <Object?>[expectedChoice]
        : <Object?>[_expectedText.trim()];
    final canSave =
        (!needsValue ||
            expectedValues.every(
              (value) => value != null && value.toString().isNotEmpty,
            )) &&
        (!questionAction || targetQuestionId != null) &&
        (!sectionAction || targetSectionId != null);
    String questionLabel(String id) => _label(
      l10n,
      _questions.firstWhere((question) => question.questionId == id),
    );
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchChoiceField<String>(
              key: const ValueKey<String>('logic-source'),
              label: l10n.hostFormRuleQuestion,
              value: _sourceId,
              options: [
                for (final question in _questions)
                  CatchSelectionMenuItem(
                    value: question.questionId,
                    label: _label(l10n, question),
                  ),
              ],
              onChanged: (value) => setState(() {
                _sourceId = value!;
                _expectedText = '';
                _expectedNumber = null;
                _expectedChoice = null;
              }),
            ),
            CatchChoiceField<HostFormLogicOperator>(
              key: const ValueKey<String>('logic-operator'),
              label: l10n.hostFormRuleOperator,
              value: operator,
              options: [
                for (final value in operators)
                  CatchSelectionMenuItem(
                    value: value,
                    label: hostFormLogicOperatorLabel(context, value),
                  ),
              ],
              onChanged: (value) => setState(() => _operator = value!),
            ),
            if (needsValue && choiceValues.isNotEmpty)
              CatchChoiceField<String>(
                key: ValueKey<String>('logic-value-$_sourceId'),
                label: l10n.hostFormRuleValue,
                value: expectedChoice,
                options: [
                  for (final value in choiceValues)
                    CatchSelectionMenuItem(
                      value: value,
                      label: _valueText(l10n, source, value),
                    ),
                ],
                onChanged: (value) => setState(() => _expectedChoice = value),
              )
            else if (needsValue && source.kind == HostFormQuestionKind.number)
              CatchNumberField(
                key: ValueKey<String>('logic-value-$_sourceId'),
                // No contract: any number a guest could type.
                label: l10n.hostFormRuleValue,
                value: _expectedNumber,
                decimals: 3,
                signed: true,
                onChanged: (value) => setState(() => _expectedNumber = value),
              )
            else if (needsValue)
              CatchTextField(
                // No contract: any text a guest could type.
                key: ValueKey<String>('logic-value-$_sourceId'),
                label: l10n.hostFormRuleValue,
                value: _expectedText,
                onChanged: (value) => setState(() => _expectedText = value),
              ),
            CatchChoiceField<HostFormLogicAction>(
              key: const ValueKey<String>('logic-action'),
              label: l10n.hostFormRuleAction,
              value: _action,
              options: [
                for (final value in HostFormLogicAction.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: hostFormLogicActionLabel(context, value),
                  ),
              ],
              onChanged: (value) => setState(() => _action = value!),
            ),
            if (questionAction && targetQuestionId != null)
              CatchChoiceField<String>(
                label: l10n.hostFormRuleTargetQuestion,
                value: targetQuestionId,
                options: [
                  for (final question in targetQuestions)
                    CatchSelectionMenuItem(
                      value: question.questionId,
                      label: questionLabel(question.questionId),
                    ),
                ],
                onChanged: (value) => setState(() => _targetQuestionId = value),
              ),
            if (sectionAction && targetSectionId != null)
              CatchChoiceField<String>(
                label: l10n.hostFormRuleTargetSection,
                value: targetSectionId,
                options: [
                  for (final section in targetSections)
                    CatchSelectionMenuItem(
                      value: section.sectionId,
                      label: hostFormSectionTitle(
                        l10n,
                        section.title,
                        sections.indexOf(section),
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _targetSectionId = value),
              ),
          ],
        ),
      ],
      title: l10n.hostFormAddRule,
      primary: CatchDockAction(
        key: const ValueKey<String>('host-form-logic-save'),
        label: l10n.hostFormRuleSave,
        onPressed: !canSave
            ? null
            : () => widget.onSave((
                questionId: _sourceId,
                operator: operator,
                expectedValues: expectedValues,
                action: _action,
                targetQuestionId: questionAction ? targetQuestionId : null,
                targetSectionId: sectionAction ? targetSectionId : null,
              )),
      ),
    );
  }
}

/// One rule to read, with the answer it compares with, and Remove rule.
class HostFormLogicRuleFactsSheet extends StatelessWidget {
  const HostFormLogicRuleFactsSheet({
    super.key,
    required this.definition,
    required this.rule,
    required this.onRemove,
  });

  final HostFormDefinition definition;
  final HostFormLogicRule rule;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final questions = [
      for (final section in definition.sections) ...section.questions,
    ];
    HostFormQuestion? question(String? id) =>
        questions.where((question) => question.questionId == id).firstOrNull;
    final target = question(rule.targetQuestionId);
    final section = definition.sections.indexed
        .where((section) => section.$2.sectionId == rule.targetSectionId)
        .firstOrNull;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            for (final condition in rule.conditions)
              if (question(condition.questionId) case final source) ...[
                CatchFactRow(
                  label: l10n.hostFormRuleQuestion,
                  value: source == null ? null : _label(l10n, source),
                ),
                CatchFactRow(
                  label: l10n.hostFormRuleOperator,
                  value: [
                    hostFormLogicOperatorLabel(context, condition.operator),
                    for (final value in condition.expectedValues)
                      if (value != null)
                        source == null
                            ? '$value'
                            : _valueText(l10n, source, '$value'),
                  ].join(' '),
                ),
              ],
            CatchFactRow(
              label: l10n.hostFormRuleAction,
              value: hostFormLogicActionLabel(context, rule.action),
            ),
            if (target != null)
              CatchFactRow(
                label: l10n.hostFormRuleTargetQuestion,
                value: _label(l10n, target),
              ),
            if (section case (final index, final section))
              CatchFactRow(
                label: l10n.hostFormRuleTargetSection,
                value: hostFormSectionTitle(l10n, section.title, index),
              ),
          ],
        ),
      ],
      title: l10n.hostFormRuleTitle,
      secondary: CatchDockAction(
        key: const ValueKey<String>('host-form-logic-remove'),
        label: l10n.hostFormRemoveRule,
        destructive: true,
        onPressed: onRemove,
      ),
    );
  }
}

/// A question's wording, or that it has none yet.
String _label(AppLocalizations l10n, HostFormQuestion question) =>
    question.label.trim().isEmpty
    ? l10n.hostFormsQuestionUntitled
    : question.label.trim();

/// An expected answer as the host reads it: a choice by its wording.
String _valueText(
  AppLocalizations l10n,
  HostFormQuestion question,
  String value,
) => question.kind == HostFormQuestionKind.boolean
    ? value == 'true'
          ? l10n.hostFormRuleTrue
          : l10n.hostFormRuleFalse
    : question.options
              .where((option) => option.value == value)
              .firstOrNull
              ?.label ??
          value;

/// The comparisons a question of [kind] supports, in menu order.
List<HostFormLogicOperator> hostFormLogicOperatorsFor(
  HostFormQuestionKind kind,
) => switch (kind) {
  HostFormQuestionKind.number => const [
    HostFormLogicOperator.equals,
    HostFormLogicOperator.notEquals,
    HostFormLogicOperator.greaterThan,
    HostFormLogicOperator.lessThan,
    HostFormLogicOperator.answered,
    HostFormLogicOperator.notAnswered,
  ],
  HostFormQuestionKind.multiChoice => const [
    HostFormLogicOperator.contains,
    HostFormLogicOperator.notContains,
    HostFormLogicOperator.answered,
    HostFormLogicOperator.notAnswered,
  ],
  HostFormQuestionKind.singleChoice || HostFormQuestionKind.boolean => const [
    HostFormLogicOperator.equals,
    HostFormLogicOperator.notEquals,
    HostFormLogicOperator.answered,
    HostFormLogicOperator.notAnswered,
  ],
  _ => const [
    HostFormLogicOperator.equals,
    HostFormLogicOperator.notEquals,
    HostFormLogicOperator.contains,
    HostFormLogicOperator.notContains,
    HostFormLogicOperator.answered,
    HostFormLogicOperator.notAnswered,
  ],
};
