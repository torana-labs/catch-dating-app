import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_about_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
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
  var _about = '';
  var _instagram = '';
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
    _about =
        data.profilePrompts
            .where(
              (answer) =>
                  answer.promptId == OnboardingController.setupAboutPromptId,
            )
            .firstOrNull
            ?.answer ??
        '';
    _instagram = data.instagramHandle ?? '';
  }

  SetupAboutState _state(MutationState<void> mutation) => SetupAboutState(
    completionOnly: widget.completionOnly,
    gender: _gender,
    interestedIn: _interestedIn,
    isSaving: mutation.isPending,
    saveErrorMessage: mutation.hasError
        ? mutationErrorMessage(mutation, l10n: context.l10n)
        : null,
  );

  /// What is being saved is fixed, so a pick now would be lost.
  bool get _saving =>
      ref.read(OnboardingController.saveProfileMutation).isPending;

  void _pickGender(Gender gender) {
    if (_saving) return;
    ref
        .read(onboardingControllerProvider.notifier)
        .clearSaveProfileErrorIfIdle();
    setState(() => _gender = gender);
    _keep();
  }

  void _toggleInterest(Gender gender) {
    if (_saving) return;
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
          aboutYou: _about,
          instagramHandle: _instagram,
        );
  }

  void _submit(SetupAboutState state) {
    final gender = state.gender;
    if (!state.canSubmit || gender == null) return;
    final controller = ref.read(onboardingControllerProvider.notifier);
    if (!widget.completionOnly) {
      final handle = _instagram.trim();
      controller.advanceToLikes(
        gender: gender,
        interestedInGenders: state.orderedInterest,
        aboutYou: _about,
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
        // Its list would be in the way when the step closes after its save.
        AbsorbPointer(
          absorbing: state.isSaving,
          child: CatchChoiceField<Gender>(
            key: OnboardingFormKeys.gender,
            label: l10n.onboardingSetupAboutLabelGender,
            help: l10n.onboardingSetupAboutHelpGender,
            value: state.gender,
            options: [
              for (final gender in SetupAboutState.genderOrder)
                CatchSelectionMenuItem(
                  value: gender,
                  label: _genderLabel(l10n, gender),
                ),
            ],
            onChanged: (gender) {
              if (gender != null) _pickGender(gender);
            },
          ),
        ),
        CatchControlField(
          label: l10n.onboardingSetupAboutLabelInterest,
          help: l10n.onboardingSetupAboutHelpInterest,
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
                  onPressed: () => _toggleInterest(gender),
                ),
            ],
          ),
        ),
        if (state.asksProfileDetails)
          CatchFormScope(
            limits: _aboutLimits,
            child: CatchSection(
              children: [
                CatchTextField.paragraph(
                  key: OnboardingFormKeys.aboutYou,
                  field: _AboutField.about,
                  label: _aboutPrompt.title,
                  example: _aboutPrompt.placeholder,
                  optional: true,
                  value: _about,
                  onChanged: (about) {
                    setState(() => _about = about);
                    _keep();
                  },
                ),
                CatchTextField(
                  key: OnboardingFormKeys.instagram,
                  field: _AboutField.instagram,
                  label: l10n.onboardingSetupAboutLabelInstagram,
                  mode: CatchTextFieldMode.handle,
                  optional: true,
                  value: _instagram,
                  onChanged: (handle) {
                    setState(() => _instagram = handle);
                    _keep();
                  },
                ),
              ],
            ),
          ),
        if (state.saveErrorMessage case final message?)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            title: l10n.onboardingNotSaved,
            body: message,
          ),
      ],
    );
  }
}

enum _AboutField { gender, about, instagram }

/// The step can't go on without a gender, so the rest says it is optional.
final _aboutLimits = <_AboutField, CatchFieldLimits>{
  _AboutField.gender: const CatchFieldLimits(required: true),
  _AboutField.about:
      CatchContractConstraints.profilePromptAnswerAnswer.limits.whenGiven,
  _AboutField.instagram:
      CatchContractConstraints.updateUserProfilePatchInstagramHandle.limits,
};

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
