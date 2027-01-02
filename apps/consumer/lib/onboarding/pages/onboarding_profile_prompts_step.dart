import 'package:catch_consumer_app/onboarding/pages/onboarding_profile_prompts_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingProfilePromptsBody extends ConsumerStatefulWidget {
  const OnboardingProfilePromptsBody({super.key, required this.frame});

  final SetupStepFrame frame;

  @override
  ConsumerState<OnboardingProfilePromptsBody> createState() =>
      _OnboardingProfilePromptsBodyState();
}

class _OnboardingProfilePromptsBodyState
    extends ConsumerState<OnboardingProfilePromptsBody> {
  final _answers = List.filled(maxProfilePromptAnswers, '');
  late final List<String> _selectedPromptIds = List.generate(
    maxProfilePromptAnswers,
    OnboardingProfilePromptsState.defaultPromptIdForSlot,
  );
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _seedPrompts();
    });
  }

  void _seedPrompts() {
    final draftPrompts = ref.read(onboardingControllerProvider).profilePrompts;
    final profilePrompts =
        ref.read(watchUserProfileProvider).asData?.value?.profilePrompts ??
        const <ProfilePromptAnswer>[];
    final seed = draftPrompts.isNotEmpty ? draftPrompts : profilePrompts;
    final state = OnboardingProfilePromptsState.fromPromptAnswers(
      prompts: seed,
    );
    setState(() {
      for (var index = 0; index < maxProfilePromptAnswers; index += 1) {
        _selectedPromptIds[index] = state.selectedPromptIdForSlot(index);
        _answers[index] = state.answerTextForSlot(index);
      }
    });
  }

  OnboardingProfilePromptsState _stateFor({
    required bool isCompleting,
    Object? completeError,
  }) {
    return OnboardingProfilePromptsState.fromSelections(
      selectedPromptIds: _selectedPromptIds,
      answerTexts: _answers,
      isCompleting: isCompleting,
      completeError: completeError,
    );
  }

  void _continue() {
    if (ref.read(OnboardingController.completeMutation).isPending) return;
    final intent = _stateFor(isCompleting: false).submitIntent();
    if (intent == null) return;
    // The answers go as they are; typing on would be lost.
    FocusManager.instance.primaryFocus?.unfocus();
    OnboardingController.completeMutation.run(ref, (tx) async {
      await tx
          .get(onboardingControllerProvider.notifier)
          .completeSocialProfile(prompts: intent.prompts);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mutation = ref.watch(OnboardingController.completeMutation);
    final state = _stateFor(
      isCompleting: mutation.isPending,
      completeError: failedMutationError(mutation),
    );

    return OnboardingProfilePromptsStep(
      frame: widget.frame,
      state: state,
      callbacks: OnboardingProfilePromptsCallbacks(
        onPromptChanged: _selectPrompt,
        onAnswerChanged: (index, answer) =>
            setState(() => _answers[index] = answer),
        onContinue: _continue,
      ),
    );
  }

  void _selectPrompt(int index, String promptId) {
    if (ref.read(OnboardingController.completeMutation).isPending) return;
    ref.read(onboardingControllerProvider.notifier).clearCompleteErrorIfIdle();
    setState(() => _selectedPromptIds[index] = promptId);
  }
}

class OnboardingProfilePromptsStep extends StatelessWidget {
  const OnboardingProfilePromptsStep({
    super.key,
    required this.frame,
    required this.state,
    required this.callbacks,
  });

  final SetupStepFrame frame;
  final OnboardingProfilePromptsState state;
  final OnboardingProfilePromptsCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    return CatchFormScope(
      limits: onboardingPromptLimits,
      child: SetupStepScreen(
        frame: frame,
        dock: CatchDock(
          summary: CatchText(
            state.progressLabel,
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.tertiary,
            numeric: true,
          ),
          primary: CatchDockAction(
            label: context.l10n.onboardingProfilePromptsPageLabelContinue,
            onPressed: state.canSubmit ? callbacks.onContinue : null,
            loading: state.isCompleting,
          ),
        ),
        children: [
          for (var index = 0; index < maxProfilePromptAnswers; index += 1)
            AbsorbPointer(
              absorbing: state.isCompleting,
              child: PromptField(
                index: index,
                answer: state.answerTextForSlot(index),
                availablePromptIds: state.availablePromptIds(index),
                selectedPromptId: state.selectedPromptIdForSlot(index),
                onPromptChanged: (promptId) =>
                    callbacks.onPromptChanged(index, promptId),
                onAnswerChanged: (answer) =>
                    callbacks.onAnswerChanged(index, answer),
              ),
            ),
          if (state.completeError case final error?)
            CatchLocalizedErrorBanner(
              error,
              title: context.l10n.onboardingNotSaved,
            ),
        ],
      ),
    );
  }
}

enum OnboardingPromptsField { answer }

/// The step can't go on without its answers.
final onboardingPromptLimits = {
  OnboardingPromptsField.answer:
      CatchContractConstraints.profilePromptAnswerAnswer.limits.needed,
};

/// One profile question, picked from a list, over its answer. Editing the
/// profile asks the same way.
class PromptField extends StatelessWidget {
  const PromptField({
    super.key,
    required this.index,
    required this.answer,
    required this.availablePromptIds,
    required this.selectedPromptId,
    required this.onPromptChanged,
    required this.onAnswerChanged,
  });

  final int index;
  final String answer;
  final List<String> availablePromptIds;
  final String selectedPromptId;
  final ValueChanged<String> onPromptChanged;
  final ValueChanged<String> onAnswerChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      children: [
        CatchChoiceField<String>(
          key: ValueKey('onboarding-prompt-question-$index'),
          label: l10n.userProfileInlineEditorPromptLabelPromptNumber(
            number: index + 1,
          ),
          value: selectedPromptId,
          options: [
            for (final promptId in availablePromptIds)
              CatchSelectionMenuItem(
                value: promptId,
                label: profilePromptDefinition(promptId).title,
              ),
          ],
          onChanged: (promptId) {
            if (promptId != null) onPromptChanged(promptId);
          },
        ),
        CatchTextField.paragraph(
          key: ValueKey('onboarding-prompt-answer-$index'),
          field: OnboardingPromptsField.answer,
          label: l10n.userProfileInlineEditorPromptLabelAnswer,
          example: profilePromptDefinition(selectedPromptId).placeholder,
          value: answer,
          onChanged: onAnswerChanged,
        ),
      ],
    );
  }
}
