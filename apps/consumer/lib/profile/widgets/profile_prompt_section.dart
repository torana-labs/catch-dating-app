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
class ProfilePromptSection extends StatefulWidget {
  const ProfilePromptSection({
    super.key,
    required this.slot,
    required this.saver,
  });

  final SelfProfilePromptSlotState slot;
  final ProfileFieldSaver saver;

  @override
  State<ProfilePromptSection> createState() => _ProfilePromptSectionState();
}

class _ProfilePromptSectionState extends State<ProfilePromptSection> {
  /// The question picked for a prompt the profile doesn't have yet.
  String? _newQuestion;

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
    final question = slot.isNew
        ? _newQuestion ?? slot.promptId
        : slot.promptId;
    return CatchFormScope(
      limits: _limits,
      child: CatchSection(
        key: ValueKey('profile-prompt-card-${slot.index}'),
        children: [
          ProfileSavedField<String>(
            key: ValueKey('profile-prompt-question-${slot.index}'),
            value: slot.promptId,
            // The answer is the saved one, never what is being typed.
            onSave: (question) {
              setState(() => _newQuestion = question);
              return _change((saved) => (question, saved?.answer ?? ''));
            },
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
            // The saved question wins, so an answer that waited for a question
            // to save doesn't bring the old one back.
            onSave: (answer) =>
                _change((saved) => (saved?.promptId ?? question, answer)),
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
