import 'package:catch_consumer_app/onboarding/pages/onboarding_profile_prompts_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/profile_validation.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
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
  late final List<TextEditingController> _controllers = List.generate(
    maxProfilePromptAnswers,
    (_) => TextEditingController(),
  );
  late final List<String> _selectedPromptIds = List.generate(
    maxProfilePromptAnswers,
    OnboardingProfilePromptsState.defaultPromptIdForSlot,
  );
  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_handlePromptChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _seedPrompts();
    });
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller
        ..removeListener(_handlePromptChanged)
        ..dispose();
    }
    super.dispose();
  }

  void _handlePromptChanged() => setState(() {});

  void _seedPrompts() {
    final draftPrompts = ref.read(onboardingControllerProvider).profilePrompts;
    final profilePrompts =
        ref.read(watchUserProfileProvider).asData?.value?.profilePrompts ??
        const <ProfilePromptAnswer>[];
    final seed = draftPrompts.isNotEmpty ? draftPrompts : profilePrompts;
    final state = OnboardingProfilePromptsState.fromPromptAnswers(
      prompts: seed,
    );
    for (var index = 0; index < maxProfilePromptAnswers; index += 1) {
      _selectedPromptIds[index] = state.selectedPromptIdForSlot(index);
      _controllers[index].text = state.answerTextForSlot(index);
    }
  }

  OnboardingProfilePromptsState _stateFor({
    required bool isCompleting,
    String? completeErrorMessage,
  }) {
    return OnboardingProfilePromptsState.fromSelections(
      selectedPromptIds: _selectedPromptIds,
      answerTexts: [for (final controller in _controllers) controller.text],
      isCompleting: isCompleting,
      completeErrorMessage: completeErrorMessage,
    );
  }

  void _continue() {
    if (ref.read(OnboardingController.completeMutation).isPending) return;
    final intent = _stateFor(isCompleting: false).submitIntent();
    if (intent == null) return;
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
      completeErrorMessage: mutation.hasError
          ? mutationErrorMessage(mutation, l10n: context.l10n)
          : null,
    );

    return OnboardingProfilePromptsStep(
      frame: widget.frame,
      state: state,
      controllers: OnboardingProfilePromptsTextControllers(
        answers: _controllers,
      ),
      callbacks: OnboardingProfilePromptsCallbacks(
        onPromptChanged: _selectPrompt,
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
    required this.controllers,
    required this.callbacks,
  });

  final SetupStepFrame frame;
  final OnboardingProfilePromptsState state;
  final OnboardingProfilePromptsTextControllers controllers;
  final OnboardingProfilePromptsCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    return SetupStepScreen(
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
        CatchSectionList(
          emptyStateOmitted: true,
          gap: CatchSpacing.s3,
          children: [
            for (var index = 0; index < maxProfilePromptAnswers; index += 1)
              PromptField(
                index: index,
                definition: state.definitionForSlot(index),
                controller: controllers.answers[index],
                availablePromptIds: state.availablePromptIds(index),
                selectedPromptId: state.selectedPromptIdForSlot(index),
                enabled: state.requestControlsEnabled,
                onPromptChanged: (promptId) {
                  callbacks.onPromptChanged(index, promptId);
                },
              ),
            if (state.hasCompleteError)
              CatchSection(
                children: [
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: state.completeErrorMessage!,
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class PromptField extends StatelessWidget {
  const PromptField({
    super.key,
    required this.index,
    required this.definition,
    required this.controller,
    required this.availablePromptIds,
    required this.selectedPromptId,
    required this.onPromptChanged,
    this.enabled = true,
  });

  final int index;
  final ProfilePromptDefinition definition;
  final TextEditingController controller;
  final List<String> availablePromptIds;
  final String selectedPromptId;
  final ValueChanged<String> onPromptChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return CatchSurface(
      key: ValueKey('onboarding-prompt-card-$index'),
      child: CatchSection(
        children: [
          CatchField<String>.choices(
            copy: catchFieldCopy(context.l10n),
            key: ValueKey('onboarding-prompt-question-$index'),
            icon: CatchIcons.quote,
            title: context.l10n.onboardingProfilePromptsPageTitleProfilePrompt,
            contract: CatchContractConstraints.profilePromptAnswerPromptId,
            contractValueBuilder: (value) => value,
            body: definition.title,
            values: availablePromptIds,
            itemLabelBuilder: (promptId) =>
                profilePromptDefinition(promptId).title,
            selected: {selectedPromptId},
            onSelectionChanged: enabled
                ? (selection) {
                    if (selection.isEmpty) return;
                    onPromptChanged(selection.single);
                  }
                : null,
            states: <WidgetState>{if (!enabled) WidgetState.disabled},
          ),
          CatchField.input(
            copy: catchFieldCopy(context.l10n),
            key: ValueKey('onboarding-prompt-answer-$index'),
            title: context.l10n.onboardingProfilePromptsPageTitleAnswer,
            contract: CatchContractConstraints.profilePromptAnswerAnswer,
            controller: controller,
            states: <WidgetState>{if (!enabled) WidgetState.disabled},
            inputHint: definition.placeholder,
            helperText: context.l10n
                .onboardingProfilePromptsPageHelpertextLengthMaximumprofilepromptanswerlength(
                  length: controller.text.length,
                  maximumProfilePromptAnswerLength:
                      maximumProfilePromptAnswerLength,
                ),
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 4,
            minLines: 3,
            inputFormatters: [
              LengthLimitingTextInputFormatter(
                maximumProfilePromptAnswerLength,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
