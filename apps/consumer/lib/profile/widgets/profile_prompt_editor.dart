import 'package:catch_consumer_app/profile/self_profile_edit_tab_state.dart';
import 'package:catch_consumer_app/profile/widgets/profile_saved_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_profiles/profiles.dart' show UpdateUserProfilePatch;
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// One prompt: a question picked from a list, over its answer.
///
/// A new prompt is saved with its first answer, as one without an answer can't
/// be kept.
class ProfilePromptEditor extends StatefulWidget with CatchOutlinedField {
  const ProfilePromptEditor({
    super.key,
    required this.slot,
    required this.saver,
  });

  final SelfProfilePromptSlotState slot;
  final ProfileFieldSaver saver;

  @override
  State<ProfilePromptEditor> createState() => _ProfilePromptEditorState();
}

class _ProfilePromptEditorState extends State<ProfilePromptEditor> {
  /// The question picked for a prompt the profile doesn't have yet.
  String? _newQuestion;

  /// Answers on their way to the profile.
  int _answering = 0;

  @override
  void didUpdateWidget(ProfilePromptEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final slot = widget.slot;
    if (slot.isNew != oldWidget.slot.isNew ||
        !slot.availablePromptIds.contains(_newQuestion)) {
      _newQuestion = null;
    }
  }

  Future<void> _ask(String question) async {
    final before = _newQuestion;
    setState(() => _newQuestion = question);
    // A prompt without an answer isn't in the profile, so nothing is sent.
    if (widget.slot.isNew && _answering == 0) return;
    try {
      // The answer is the saved one, never what is being typed.
      await _change((saved) => (question, saved?.answer ?? ''));
    } on Object {
      if (mounted) setState(() => _newQuestion = before);
      rethrow;
    }
  }

  Future<void> _answer(String answer, String question) async {
    _answering++;
    try {
      // The saved question wins, so an answer that waited for a question to
      // save doesn't bring the old one back.
      await _change((saved) => (saved?.promptId ?? question, answer));
    } finally {
      _answering--;
    }
  }

  /// Changes one prompt of the latest saved profile, and leaves it as it is
  /// when that changes nothing.
  Future<void> _change(
    (String question, String answer) Function(ProfilePromptAnswer? saved) to,
  ) => widget.saver.saveFieldsFromLatest((latest) {
    final index = widget.slot.index;
    final current = normalizeProfilePromptAnswers(latest.profilePrompts);
    final (question, answer) = to(current.elementAtOrNull(index));
    final updated = replaceProfilePromptAnswerAtIndex(
      current: current,
      index: index,
      definition: profilePromptDefinition(question),
      answer: answer,
    );
    return listEquals(updated, current)
        ? UpdateUserProfilePatch.raw(const {})
        : UpdateUserProfilePatch(profilePrompts: updated);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final slot = widget.slot;
    final question = slot.isNew ? _newQuestion ?? slot.promptId : slot.promptId;
    return CatchFormScope(
      limits: _limits,
      child: CatchSection(
        key: ValueKey('profile-prompt-card-${slot.index}'),
        children: [
          ProfileSavedField<String>(
            key: ValueKey('profile-prompt-question-${slot.index}'),
            value: question,
            onSave: _ask,
            builder: (_, saved) => CatchChoiceField<String>(
              label: l10n.userProfileInlineEditorPromptLabelPromptNumber(
                number: slot.index + 1,
              ),
              value: saved.value,
              options: [
                for (final promptId in slot.availablePromptIds)
                  CatchSelectionMenuItem(
                    value: promptId,
                    label: profilePromptDefinition(promptId).title,
                  ),
              ],
              onChanged: (promptId) {
                if (promptId != null) saved.pick(promptId);
              },
            ),
          ),
          ProfileSavedField<String>(
            key: ValueKey('profile-prompt-answer-${slot.index}'),
            value: slot.displayText,
            clean: normalizeProfilePromptAnswer,
            problem: validateOptionalProfilePromptAnswer,
            onSave: (answer) => _answer(answer, question),
            builder: (_, saved) => CatchTextField.paragraph(
              field: _PromptField.answer,
              label: l10n.userProfileInlineEditorPromptLabelAnswer,
              example: profilePromptDefinition(question).placeholder,
              value: saved.value,
              error: saved.problem,
              status: saved.status,
              onChanged: saved.type,
            ),
          ),
        ],
      ),
    );
  }
}

enum _PromptField { answer }

final _limits = {
  _PromptField.answer:
      CatchContractConstraints.profilePromptAnswerAnswer.limits.whenGiven,
};
