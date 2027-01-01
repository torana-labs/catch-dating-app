import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/launch_access_repository.dart';
import 'package:catch_account/domain/launch_access_application.dart';
import 'package:catch_consumer_app/launch_access/launch_access_controller.dart';
import 'package:catch_consumer_app/onboarding/onboarding_flow_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class LaunchAccessApplicationScreen extends ConsumerWidget {
  const LaunchAccessApplicationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return CatchAsyncBoundary<String?>(
      value: ref.watch(uidProvider),
      onRetry: () => ref.invalidate(uidProvider),
      loadingBuilder: (_) => const LaunchAccessApplicationForm.loading(),
      errorBuilder: (context, error, _, onRetry) => LaunchAccessStatusBody(
        data: catchDataFailed(
          context,
          error,
          failed: l10n.launchAccessFailed,
          errorContext: AppErrorContext.auth,
          onRetry: onRetry,
        ),
      ),
      builder: (context, uid) {
        if (uid == null || uid.isEmpty) {
          return LaunchAccessStatusBody(
            data: CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.mobile,
                title: l10n
                    .launchAccessLaunchAccessApplicationScreenTitleVerifyYourPhone,
                message: l10n
                    .launchAccessLaunchAccessApplicationScreenMessagePhoneVerificationIsRequired,
                actions: [
                  CatchButton(
                    label: l10n.sharedActionSignIn,
                    onPressed: () => context.go(
                      signInLocation(from: Routes.launchAccessScreen.path),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        final provider = watchLaunchAccessApplicationProvider(uid);
        return CatchAsyncBoundary<LaunchAccessApplication?>(
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          loadingBuilder: (_) => const LaunchAccessApplicationForm.loading(),
          errorBuilder: (context, error, _, onRetry) => LaunchAccessStatusBody(
            data: catchDataFailed(
              context,
              error,
              failed: l10n.launchAccessFailed,
              errorContext: AppErrorContext.auth,
              onRetry: onRetry,
            ),
          ),
          builder: (context, application) {
            if (application == null || application.status.canEditApplication) {
              return LaunchAccessApplicationForm(
                key: ValueKey<String>(uid),
                application: application,
              );
            }
            final approved = application.status.unlocksProfileCreation;
            return LaunchAccessStatusBody(
              decided: true,
              data: CatchData.empty(
                CatchEmptyState(
                  icon: approved ? CatchIcons.success : CatchIcons.pending,
                  title: approved
                      ? l10n.launchAccessApprovedTitle
                      : application.status.label,
                  message: approved
                      ? l10n.launchAccessLaunchAccessApplicationScreenMessageAccessIsApprovedProfile
                      : l10n.launchAccessLaunchAccessApplicationScreenMessageYourApplicationIsSaved,
                  actions: [
                    if (approved)
                      CatchButton(
                        label: l10n.sharedActionFindEvents,
                        onPressed: () => context.go(Routes.exploreScreen.path),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// The page when there is no form to fill in: what was decided, what is needed
/// first, or that it did not load.
class LaunchAccessStatusBody extends StatelessWidget {
  const LaunchAccessStatusBody({
    super.key,
    required this.data,
    this.decided = false,
  });

  final CatchData<void> data;
  final bool decided;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: decided
            ? context.l10n.launchAccessDecidedTitle
            : context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenTitleApplyForAccess,
        back: const CatchTopBarBack(),
      ),
      body: CatchDataBody<void>(
        data: data,
        sample: null,
        sectionsBuilder: (_) => const [],
      ),
    ),
  );
}

class LaunchAccessApplicationForm extends ConsumerStatefulWidget {
  const LaunchAccessApplicationForm({super.key, this.application})
    : loading = false;

  /// The form's own shape while it is read whether there is an application.
  const LaunchAccessApplicationForm.loading({super.key})
    : application = null,
      loading = true;

  final LaunchAccessApplication? application;
  final bool loading;

  @override
  ConsumerState<LaunchAccessApplicationForm> createState() =>
      _LaunchAccessApplicationFormState();
}

class _LaunchAccessApplicationFormState
    extends ConsumerState<LaunchAccessApplicationForm> {
  final _formKey = GlobalKey<FormState>();
  bool _seededFromApplication = false;
  bool _submitted = false;

  /// The first page asks what the city needs to know, the second the rest.
  bool _second = false;

  /// Whether the page on show was sent on with something missing.
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _seedFromApplication();
  }

  @override
  void didUpdateWidget(covariant LaunchAccessApplicationForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.application?.uid != widget.application?.uid) {
      _seededFromApplication = false;
      _seedFromApplication();
    }
  }

  void _seedFromApplication() {
    final application = widget.application;
    // What was submitted here comes back; the draft may have gone on since.
    if (_seededFromApplication || _submitted || application == null) return;
    // A provider may not change while the screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(launchAccessControllerProvider.notifier)
          .seedFromApplication(application);
    });
    _seededFromApplication = true;
  }

  /// Changes the draft and takes away why the last submit failed. While one is
  /// on its way a pick stays as it was sent; what is [typed] is always kept,
  /// or the box would show words the draft does not have.
  void _edit(
    void Function(LaunchAccessController draft) change, {
    bool typed = false,
  }) {
    final submit = LaunchAccessController.submitMutation;
    final submitting = ref.read(submit).isPending;
    if (submitting && !typed) return;
    if (!submitting) submit.reset(ref);
    change(ref.read(launchAccessControllerProvider.notifier));
  }

  /// Checks the form and, by hand, what it can't: [picked]; what is missing
  /// then says so where it is.
  bool _check({required bool picked}) {
    final typed = _formKey.currentState!.validate();
    setState(() => _checked = !typed || !picked);
    return typed && picked;
  }

  void _next() {
    final draft = ref.read(launchAccessControllerProvider);
    if (!_check(picked: draft.city.trim().isNotEmpty)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _second = true);
  }

  Future<void> _submit() async {
    final draft = ref.read(launchAccessControllerProvider);
    if (!_check(picked: _saysWhy(draft.whyCatch))) {
      return;
    }
    _submitted = true;
    try {
      await LaunchAccessController.submitMutation.run(ref, (tx) async {
        await tx.get(launchAccessControllerProvider.notifier).submit();
      });
    } on Object {
      // The mutation keeps the failure for the notice over the button.
      return;
    }
    if (!mounted) return;
    showCatchNotice(
      context,
      context
          .l10n
          .launchAccessLaunchAccessApplicationScreenMessageYourApplicationIsSaved,
      tone: CatchNoticeTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final draft = ref.watch(launchAccessControllerProvider);
    final mutation = ref.watch(LaunchAccessController.submitMutation);
    return PopScope(
      canPop: !_second,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _second = false);
      },
      child: Form(
        key: _formKey,
        autovalidateMode: _checked
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: CatchFormScope(
          limits: _launchLimits,
          child: SetupStepScreen(
            key: ValueKey<bool>(_second),
            frame: SetupStepFrame(
              topBar: OnboardingTopBarState(
                title: _second
                    ? l10n.launchAccessSecondTitle
                    : l10n.launchAccessLaunchAccessApplicationScreenTitleApplyForAccess,
                subtitle: null,
                stepNumber: _second ? 2 : 1,
                stepTotal: 2,
                canGoBack: true,
              ),
              onBack: () => unawaited(Navigator.of(context).maybePop()),
            ),
            dock: CatchDock(
              primary: _second
                  ? CatchDockAction(
                      label: widget.application == null
                          ? l10n.launchAccessLaunchAccessApplicationScreenLabelSubmitApplication
                          : l10n.launchAccessLaunchAccessApplicationScreenLabelUpdateApplication,
                      loading: mutation.isPending,
                      onPressed: () => unawaited(_submit()),
                    )
                  : CatchDockAction(
                      label: l10n.onboardingSetupActionNext,
                      onPressed: widget.loading ? null : _next,
                    ),
            ),
            children: [
              for (final section
                  in _second
                      ? [
                          CatchSection(
                            children: [
                              CatchControlField(
                                label: l10n
                                    .launchAccessLaunchAccessApplicationScreenLabelBestTimes,
                                child:
                                    CatchChoiceInput<
                                      LaunchAccessAvailabilityWindow
                                    >.form(
                                      copy: catchFieldLabelTextCopy(l10n),
                                      label: null,
                                      contract: CatchContractConstraints
                                          .accessApplicationDocumentAvailabilityWindows,
                                      contractValueBuilder: (value) =>
                                          value.name,
                                      values:
                                          LaunchAccessAvailabilityWindow.values,
                                      itemLabelBuilder: (value) => value.label,
                                      selected: draft.availabilityWindows,
                                      mode: CatchChipMode.multiple,
                                      onValidate: (_) =>
                                          draft.availabilityWindows.isEmpty
                                          ? l10n.launchAccessValidationChooseTime
                                          : null,
                                      onChanged: (next) => _edit(
                                        (form) =>
                                            form.setAvailabilityWindows(next),
                                      ),
                                    ),
                              ),
                              CatchTextField(
                                field: _LaunchField.instagram,
                                label: l10n
                                    .launchAccessLaunchAccessApplicationScreenTitleInstagram,
                                mode: CatchTextFieldMode.handle,
                                optional: true,
                                value: draft.instagramHandle,
                                onChanged: (handle) => _edit(
                                  (form) => form.setInstagramHandle(handle),
                                  typed: true,
                                ),
                              ),
                              CatchTextField(
                                field: _LaunchField.referral,
                                label: l10n
                                    .launchAccessLaunchAccessApplicationScreenTitleWhoReferredYou,
                                mode: CatchTextFieldMode.name,
                                optional: true,
                                value: draft.referralSource,
                                onChanged: (source) => _edit(
                                  (form) => form.setReferralSource(source),
                                  typed: true,
                                ),
                              ),
                              CatchTextField.paragraph(
                                field: _LaunchField.why,
                                label: l10n
                                    .launchAccessLaunchAccessApplicationScreenTitleWhyDoYouWant,
                                error: _checked && !_saysWhy(draft.whyCatch)
                                    ? l10n.launchAccessValidationTellUsMore
                                    : null,
                                value: draft.whyCatch,
                                onChanged: (why) => _edit(
                                  (form) => form.setWhyCatch(why),
                                  typed: true,
                                ),
                              ),
                            ],
                          ),
                          if (mutation.hasError)
                            CatchNotice.inline(
                              tone: CatchNoticeTone.danger,
                              body: mutationErrorMessage(mutation, l10n: l10n),
                            ),
                        ]
                      : [
                          CatchSection(
                            children: [
                              CatchChoiceField<String>(
                                label: l10n
                                    .launchAccessLaunchAccessApplicationScreenTitleCity,
                                placeholder: l10n
                                    .launchAccessLaunchAccessApplicationScreenHinttextSelectCity,
                                error: _checked && draft.city.trim().isEmpty
                                    ? l10n.launchAccessValidationChooseCity
                                    : null,
                                value: draft.city.isEmpty ? null : draft.city,
                                options: [
                                  for (final city in defaultCityOptions)
                                    if (city.profileSelectable)
                                      CatchSelectionMenuItem(
                                        value: city.effectiveMarketId,
                                        label: city.label,
                                      ),
                                ],
                                onChanged: (city) =>
                                    _edit((form) => form.setCity(city ?? '')),
                              ),
                              CatchTextField(
                                field: _LaunchField.inviteCode,
                                label: l10n
                                    .launchAccessLaunchAccessApplicationScreenTitleInviteCode,
                                mode: CatchTextFieldMode.code,
                                optional: true,
                                value: draft.inviteCode,
                                onChanged: (code) => _edit(
                                  (form) => form.setInviteCode(code),
                                  typed: true,
                                ),
                              ),
                            ],
                          ),
                          CatchControlField(
                            label: l10n
                                .launchAccessLaunchAccessApplicationScreenLabelJoiningAs,
                            child: CatchPageTabBar<LaunchAccessRole>.segmented(
                              options: [
                                for (final role in LaunchAccessRole.values)
                                  CatchOption(value: role, label: role.label),
                              ],
                              selected: draft.role,
                              onChanged: (role) =>
                                  _edit((form) => form.setRole(role)),
                            ),
                          ),
                          CatchControlField(
                            label: l10n
                                .launchAccessLaunchAccessApplicationScreenLabelEventsYouWouldShow,
                            child: CatchChoiceInput<LaunchAccessEventType>.form(
                              copy: catchFieldLabelTextCopy(l10n),
                              label: null,
                              contract: CatchContractConstraints
                                  .accessApplicationDocumentEventTypes,
                              contractValueBuilder: (value) => value.name,
                              values: LaunchAccessEventType.values,
                              itemLabelBuilder: (value) => value.label,
                              selected: draft.eventTypes,
                              mode: CatchChipMode.multiple,
                              onValidate: (_) => draft.eventTypes.isEmpty
                                  ? l10n.launchAccessValidationChooseEventType
                                  : null,
                              onChanged: (next) =>
                                  _edit((form) => form.setEventTypes(next)),
                            ),
                          ),
                        ])
                CatchSkeleton.content(enabled: widget.loading, child: section),
            ],
          ),
        ),
      ),
    );
  }
}

/// Twelve characters is the least that says anything.
bool _saysWhy(String why) => why.trim().length >= 12;

enum _LaunchField { inviteCode, instagram, referral, why }

/// The form needs these answers; the stored document may hold none.
final _launchLimits = <_LaunchField, CatchFieldLimits>{
  _LaunchField.inviteCode:
      CatchContractConstraints.accessApplicationDocumentInviteCode.limits,
  _LaunchField.instagram:
      CatchContractConstraints.accessApplicationDocumentInstagramHandle.limits,
  _LaunchField.referral:
      CatchContractConstraints.accessApplicationDocumentReferralSource.limits,
  _LaunchField.why:
      CatchContractConstraints.accessApplicationDocumentWhyCatch.limits.needed,
};
