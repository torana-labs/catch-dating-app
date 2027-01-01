import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_you_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Setup step 1: what people call you, and your birthday.
class SetupYouStepBody extends ConsumerStatefulWidget {
  const SetupYouStepBody({
    super.key,
    required this.frame,
    this.completionOnly = false,
    this.eventRequirements,
  });

  final SetupStepFrame frame;

  /// A completion visit asks for the birthday only and saves at once.
  final bool completionOnly;
  final List<String>? eventRequirements;

  @override
  ConsumerState<SetupYouStepBody> createState() => _SetupYouStepBodyState();
}

class _SetupYouStepBodyState extends ConsumerState<SetupYouStepBody> {
  final _formKey = GlobalKey<FormState>();
  var _firstName = '';
  var _lastName = '';
  final _dateController = TextEditingController();
  DateTime? _selectedDate;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    final data = ref.read(onboardingControllerProvider);
    _firstName = data.firstName;
    _lastName = data.lastName;
    _selectedDate = data.dateOfBirth;
    _dateController.text = data.dateOfBirth == null
        ? ''
        : AppTimeFormatters.monthDayYear(data.dateOfBirth!);
  }

  @override
  void dispose() {
    _dateController.dispose();
    super.dispose();
  }

  SetupYouState _state() {
    final mutation = ref.read(OnboardingController.saveProfileMutation);
    return SetupYouState.fromDraft(
      completionOnly: widget.completionOnly,
      eventRequirements: widget.eventRequirements,
      isSaving: mutation.isPending,
      saveErrorMessage: mutation.hasError
          ? mutationErrorMessage(mutation, l10n: context.l10n)
          : null,
      dateOfBirth: _selectedDate,
      today: DateTime.now(),
      l10n: context.l10n,
    );
  }

  Future<void> _pickDate(SetupYouDatePickerRequest request) async {
    if (ref.read(OnboardingController.saveProfileMutation).isPending) return;
    final picked = await showCatchDatePicker(
      copy: catchDatePickerCopy(context.l10n),
      context: context,
      initialDate: request.initialDate,
      firstDate: request.firstDate,
      lastDate: request.lastDate,
      title: request.title,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = picked;
      _dateController.text = AppTimeFormatters.monthDayYear(picked);
    });
    if (_submitted) _formKey.currentState?.validate();
  }

  void _submit() {
    if (ref.read(OnboardingController.saveProfileMutation).isPending) return;
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;

    final controller = ref.read(onboardingControllerProvider.notifier);
    if (!widget.completionOnly) {
      controller.advanceToAbout(
        firstName: _firstName.trim(),
        lastName: _lastName.trim(),
        dateOfBirth: _selectedDate,
      );
      return;
    }

    final data = ref.read(onboardingControllerProvider);
    controller.setNameDob(
      firstName: data.firstName,
      lastName: data.lastName,
      dateOfBirth: _selectedDate,
      phoneNumber: data.phoneNumber,
      countryCode: data.countryCode,
    );
    final requirements = widget.eventRequirements;
    final needsCohort =
        requirements == null || requirements.contains('cohortRestricted');
    if (needsCohort &&
        (data.gender == null || data.interestedInGenders.isEmpty)) {
      controller.goToStepAndSaveDraft(OnboardingController.aboutStep);
      return;
    }
    // The mutation retains failures for the inline error banner and retry.
    OnboardingController.saveProfileMutation.run(ref, (tx) async {
      await tx
          .get(onboardingControllerProvider.notifier)
          .saveProfile(
            socialIdentityOnly: true,
            eventRequirements: requirements,
          );
    }).ignore();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(OnboardingController.saveProfileMutation);
    final state = _state();
    final l10n = context.l10n;
    final fieldCopy = catchFieldCopy(l10n);
    final disabled = {if (state.isSaving) WidgetState.disabled};

    return Form(
      key: _formKey,
      autovalidateMode: _submitted
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: CatchFormScope(
        limits: _youLimits,
        child: SetupStepScreen(
          frame: widget.frame,
          dock: CatchDock(
            primary: CatchDockAction(
              key: OnboardingFormKeys.next,
              label: widget.completionOnly
                  ? l10n.onboardingSetupActionSave
                  : l10n.onboardingSetupActionNext,
              loading: state.isSaving,
              onPressed: _submit,
            ),
          ),
          children: [
            CatchSection(
              children: [
                if (state.asksName)
                  CatchTextField(
                    key: OnboardingFormKeys.firstName,
                    field: _YouField.firstName,
                    label: l10n.onboardingSetupYouLabelFirstName,
                    help: l10n.onboardingSetupYouHelpFirstName,
                    mode: CatchTextFieldMode.firstName,
                    autofocus: _firstName.isEmpty,
                    value: _firstName,
                    onChanged: state.isSaving
                        ? null
                        : (name) => setState(() => _firstName = name),
                  ),
                if (state.asksName)
                  CatchTextField(
                    key: OnboardingFormKeys.lastName,
                    field: _YouField.lastName,
                    label: l10n.onboardingSetupYouLabelLastName,
                    help: l10n.onboardingSetupYouHelpLastName,
                    optional: true,
                    mode: CatchTextFieldMode.lastName,
                    value: _lastName,
                    onChanged: state.isSaving
                        ? null
                        : (name) => setState(() => _lastName = name),
                  ),
                CatchField.input(
                  copy: fieldCopy,
                  key: OnboardingFormKeys.dateOfBirth,
                  states: disabled,
                  labelMode: state.birthdayRequired
                      ? CatchFieldLabelTextMode.visible
                      : CatchFieldLabelTextMode.optional,
                  title: l10n.onboardingSetupYouLabelBirthday,
                  // The page says whether it needs a birthday, not the draft.
                  contract: CatchContractConstraints
                      .mobileFormStateOnboardingDateOfBirthText
                      .limits
                      .constraints,
                  controller: _dateController,
                  inputMode: CatchTextInputMode.readOnly,
                  onTap: () => _pickDate(state.datePickerRequest),
                  icon: CatchIcons.date,
                  suffixText: state.age == null
                      ? null
                      : l10n.onboardingSetupYouAge(age: state.age!),
                  helperText: l10n.onboardingSetupYouHelpBirthday,
                  onValidate: (_) => state.validateDateOfBirth(),
                ),
              ],
            ),
            if (state.saveErrorMessage case final message?)
              CatchNotice.inline(tone: CatchNoticeTone.danger, body: message),
          ],
        ),
      ),
    );
  }
}

enum _YouField { firstName, lastName }

/// The draft may hold an empty first name; the page can't go on without one.
final _youLimits = <_YouField, CatchFieldLimits>{
  _YouField.firstName:
      CatchContractConstraints.onboardingDraftDocumentFirstName.limits.needed,
  _YouField.lastName:
      CatchContractConstraints.onboardingDraftDocumentLastName.limits,
};
