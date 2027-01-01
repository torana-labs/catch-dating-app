import 'package:catch_forms/domain/forms/host_form_question.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_host_app/forms/form_question_sheet.dart';
import 'package:catch_host_app/forms/form_questions_state.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The question builder in board order: the lead, what stops the draft
/// saving or publishing, then the questions under their sections. Each
/// question opens its sheet, each section ends in Add question, and Add
/// section ends the page.
class HostFormQuestionsBody extends StatelessWidget {
  const HostFormQuestionsBody({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onAdd,
    required this.onEditSection,
    required this.onAddSection,
    required this.onReload,
  });

  final HostFormQuestionsState state;
  final ValueChanged<HostFormQuestionSlot> onOpen;

  /// Adds a question to the section at this place.
  final ValueChanged<int> onAdd;

  /// Opens a section's sheet, by section id.
  final ValueChanged<String> onEditSection;
  final VoidCallback onAddSection;

  /// Reads the form again after it changed elsewhere.
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostFormQuestionsState>(
      lane: CatchPageBodySize.reading,
      header: CatchText(
        l10n.hostFormsQuestionsLead,
        tone: CatchTextTone.secondary,
      ),
      data: state.status == HostFormQuestionsStatus.loading
          ? const CatchData.loading()
          : CatchData.ready(state),
      sample: HostFormQuestionsState(
        status: HostFormQuestionsStatus.content,
        sections: HostFormQuestionsState.sectionsOf(hostFormPreviewSample),
        questions: HostFormQuestionsState.slots(hostFormPreviewSample),
      ),
      sectionsBuilder: (state) => [
        if (state.save == HostFormQuestionsSave.conflict)
          CatchNotice.inline(
            key: const ValueKey<String>('host-forms-questions-conflict'),
            title: l10n.hostFormConflictTitle,
            body: l10n.hostFormConflictBody,
            tone: CatchNoticeTone.warning,
            actions: [
              CatchNoticeAction(
                label: l10n.hostFormReload,
                onPressed: onReload,
              ),
            ],
          ),
        if (state.issues case [final first, ...])
          CatchNotice.inline(
            key: const ValueKey<String>('host-forms-questions-issues'),
            title: l10n.hostFormValidationTitle(count: state.issues.length),
            body: first,
            tone: state.blocked
                ? CatchNoticeTone.danger
                : CatchNoticeTone.warning,
          ),
        for (final (index, section) in state.sections.indexed)
          CatchSection(
            key: ValueKey<String>('host-forms-section-${section.sectionId}'),
            title: hostFormSectionTitle(l10n, section.title, index),
            action: CatchSectionAction(
              label: l10n.hostFormsSectionEdit,
              onPressed: () => onEditSection(section.sectionId),
            ),
            children: [
              for (final slot in state.questions)
                if (slot.sectionIndex == index)
                  CatchLinkRow(
                    key: ValueKey<String>(
                      'host-forms-question-${slot.question.questionId}',
                    ),
                    title: slot.question.label.trim().isEmpty
                        ? l10n.hostFormsQuestionUntitled
                        : slot.question.label.trim(),
                    support: _about(l10n, slot.question),
                    onTap: () => onOpen(slot),
                  ),
              CatchLinkRow(
                key: ValueKey<String>('host-forms-add-${section.sectionId}'),
                title: l10n.hostFormAddQuestion,
                onTap: () => onAdd(index),
              ),
            ],
          ),
        CatchButton(
          key: const ValueKey<String>('host-forms-add-section'),
          label: l10n.hostFormAddSection,
          variant: CatchButtonVariant.secondary,
          leading: CatchIcon(CatchIcons.add),
          fullWidth: true,
          onPressed: onAddSection,
        ),
      ],
    );
  }

  /// A question's kind and whether it must be answered, then its choices.
  static String _about(AppLocalizations l10n, HostFormQuestion question) => [
    [
      hostFormQuestionKindText(l10n, question.kind),
      question.required
          ? l10n.hostFormsQuestionRequired
          : l10n.hostFormsQuestionOptional,
    ].join(' · '),
    if (question.options.isNotEmpty)
      [
        for (final (index, option) in question.options.indexed)
          hostFormChoiceLabel(l10n, option.label, index),
      ].join(' · '),
  ].join('\n');
}
