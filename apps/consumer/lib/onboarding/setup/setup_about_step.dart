import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_about_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Setup step 2: a bit about you.
class SetupAboutStepBody extends ConsumerStatefulWidget {
  const SetupAboutStepBody({
    super.key,
    required this.frame,
    this.completionOnly = false,
    this.eventRequirements,
  });

  final SetupStepFrame frame;

  /// A completion visit asks gender and who they'd like to meet, then saves.
  final bool completionOnly;
  final List<String>? eventRequirements;

  @override
  ConsumerState<SetupAboutStepBody> createState() => _SetupAboutStepBodyState();
}

class _SetupAboutStepBodyState extends ConsumerState<SetupAboutStepBody> {
  final _aboutController = TextEditingController();
  final _instagramController = TextEditingController();
  Gender? _gender;
  Set<Gender> _interestedIn = {};

  static final _aboutPrompt = profilePromptDefinition(
    OnboardingController.setupAboutPromptId,
  );

  @override
  void initState() {
    super.initState();
    final data = ref.read(onboardingControllerProvider);
    _gender = data.gender;
    _interestedIn = {...data.interestedInGenders};
    _aboutController.text =
        data.profilePrompts
            .where(
              (answer) =>
                  answer.promptId == OnboardingController.setupAboutPromptId,
            )
            .firstOrNull
            ?.answer ??
        '';
    _instagramController.text = data.instagramHandle ?? '';
  }

  @override
  void dispose() {
    _aboutController.dispose();
    _instagramController.dispose();
    super.dispose();
  }

  SetupAboutState _state(MutationState<void> mutation) => SetupAboutState(
    completionOnly: widget.completionOnly,
    gender: _gender,
    interestedIn: _interestedIn,
    isSaving: mutation.isPending,
    saveErrorMessage: mutation.hasError
        ? mutationErrorMessage(mutation, l10n: context.l10n)
        : null,
    eventRequirements: widget.eventRequirements,
  );

  void _pickGender(Gender gender) {
    ref
        .read(onboardingControllerProvider.notifier)
        .clearSaveProfileErrorIfIdle();
    setState(() => _gender = gender);
    _keep();
  }

  void _toggleInterest(Gender gender) {
    ref
        .read(onboardingControllerProvider.notifier)
        .clearSaveProfileErrorIfIdle();
    setState(() {
      _interestedIn = _interestedIn.contains(gender)
          ? ({..._interestedIn}..remove(gender))
          : {..._interestedIn, gender};
    });
    _keep();
  }

  /// Setup keeps what is filled in so far; a completion visit saves only when
  /// it is done.
  void _keep() {
    if (widget.completionOnly) return;
    ref
        .read(onboardingControllerProvider.notifier)
        .keepAbout(
          gender: _gender,
          interestedInGenders: SetupAboutState.genderOrder
              .where(_interestedIn.contains)
              .toList(),
          aboutYou: _aboutController.text,
          instagramHandle: _instagramController.text,
        );
  }

  void _submit(SetupAboutState state) {
    final gender = state.gender;
    if (!state.canSubmit || gender == null) return;
    final controller = ref.read(onboardingControllerProvider.notifier);
    if (!widget.completionOnly) {
      final handle = _instagramController.text.trim();
      controller.advanceToLikes(
        gender: gender,
        interestedInGenders: state.orderedInterest,
        aboutYou: _aboutController.text,
        instagramHandle: handle.isEmpty ? null : handle,
      );
      return;
    }
    controller.setGenderInterest(
      gender: gender,
      interestedInGenders: state.orderedInterest,
    );
    // The mutation retains failures for the inline error banner and retry.
    OnboardingController.saveProfileMutation.run(ref, (tx) async {
      await tx
          .get(onboardingControllerProvider.notifier)
          .saveProfile(
            socialIdentityOnly: true,
            eventRequirements: widget.eventRequirements,
          );
    }).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final mutation = ref.watch(OnboardingController.saveProfileMutation);
    final state = _state(mutation);
    final l10n = context.l10n;
    final fieldCopy = catchFieldCopy(l10n);
    final enabled = !state.isSaving;

    final primaryLabel = state.missingGender
        ? l10n.onboardingSetupAboutActionPickGender
        : state.missingInterest
        ? l10n.onboardingSetupAboutActionPickInterest
        : widget.completionOnly
        ? l10n.onboardingSetupActionSave
        : l10n.onboardingSetupActionNext;

    return SetupStepScreen(
      frame: widget.frame,
      dock: CatchDock(
        primary: CatchDockAction(
          key: OnboardingFormKeys.next,
          label: primaryLabel,
          loading: state.isSaving,
          onPressed: state.canSubmit ? () => _submit(state) : null,
        ),
      ),
      children: [
        SetupStepSection(
          label: l10n.onboardingSetupAboutLabelGender,
          note: CatchText(
            l10n.onboardingSetupAboutHelpGender,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          child: CatchStack(
            key: OnboardingFormKeys.gender,
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g6,
            wrap: true,
            children: [
              for (final gender in SetupAboutState.genderOrder)
                CatchChip.choice(
                  label: _genderLabel(l10n, gender),
                  selected: state.gender == gender,
                  mode: CatchChipMode.single,
                  onPressed: enabled ? () => _pickGender(gender) : null,
                ),
            ],
          ),
        ),
        if (state.asksInterest)
          SetupStepSection(
            label: l10n.onboardingSetupAboutLabelInterest,
            note: CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g6,
              align: CatchStackAlign.center,
              children: [
                CatchIcon(CatchIcons.locked, size: CatchIconSize.xs),
                Flexible(
                  child: CatchText(
                    l10n.onboardingSetupAboutHelpInterest,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.success,
                  ),
                ),
              ],
            ),
            child: CatchStack(
              key: OnboardingFormKeys.interestedIn,
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g6,
              wrap: true,
              children: [
                for (final gender in SetupAboutState.genderOrder)
                  CatchChip.choice(
                    label: _interestLabel(l10n, gender),
                    selected: state.interestedIn.contains(gender),
                    mode: CatchChipMode.multiple,
                    onPressed: enabled ? () => _toggleInterest(gender) : null,
                  ),
              ],
            ),
          ),
        if (state.asksProfileDetails)
          CatchSection(
            children: [
              CatchField.input(
                copy: fieldCopy,
                key: OnboardingFormKeys.aboutYou,
                labelMode: CatchFieldLabelTextMode.optional,
                title: _aboutPrompt.title,
                placeholder: _aboutPrompt.placeholder,
                contract: CatchContractConstraints.profilePromptAnswerAnswer,
                controller: _aboutController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 5,
                onChanged: (_) => _keep(),
              ),
              CatchField.input(
                copy: fieldCopy,
                key: OnboardingFormKeys.instagram,
                labelMode: CatchFieldLabelTextMode.optional,
                title: l10n.onboardingSetupAboutLabelInstagram,
                contract: CatchContractConstraints
                    .updateUserProfilePatchInstagramHandle,
                controller: _instagramController,
                prefixText: '@',
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.username],
                onChanged: (_) => _keep(),
              ),
            ],
          ),
        if (state.saveErrorMessage case final message?)
          CatchBanner.error(message: message),
      ],
    );
  }
}

String _genderLabel(AppLocalizations l10n, Gender gender) => switch (gender) {
  Gender.woman => l10n.onboardingSetupAboutGenderWoman,
  Gender.man => l10n.onboardingSetupAboutGenderMan,
  Gender.nonBinary => l10n.onboardingSetupAboutGenderNonBinary,
  Gender.other => l10n.onboardingSetupAboutGenderAnother,
};

String _interestLabel(AppLocalizations l10n, Gender gender) => switch (gender) {
  Gender.woman => l10n.onboardingSetupAboutInterestWomen,
  Gender.man => l10n.onboardingSetupAboutInterestMen,
  Gender.nonBinary => l10n.onboardingSetupAboutInterestNonBinary,
  Gender.other => l10n.onboardingSetupAboutInterestAnother,
};
