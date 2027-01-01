import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/launch_access_repository.dart';
import 'package:catch_account/domain/launch_access_application.dart';
import 'package:catch_consumer_app/launch_access/launch_access_controller.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class LaunchAccessApplicationScreen extends ConsumerWidget {
  const LaunchAccessApplicationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final uidAsync = ref.watch(uidProvider);
    final uid = catchAsyncStateFromAsyncValue(uidAsync).value ?? '';
    final application = uid.isEmpty
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchLaunchAccessApplicationProvider(uid)),
          ).value;
    final decided =
        application != null && !application.status.canEditApplication;

    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: decided
              ? l10n.launchAccessDecidedTitle
              : l10n.launchAccessLaunchAccessApplicationScreenTitleApplyForAccess,
          back: const CatchTopBarBack(),
        ),
        body: CatchAsyncBoundary<String?>(
          value: uidAsync,
          builder: (context, uid) {
            if (uid == null || uid.isEmpty) {
              return CatchPageBody.sections([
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
              ]);
            }
            return CatchAsyncBoundary<LaunchAccessApplication?>(
              value: ref.watch(watchLaunchAccessApplicationProvider(uid)),
              loadingBuilder: (_) => const LaunchAccessLoadingBody(),
              errorContext: AppErrorContext.auth,
              onRetry: () =>
                  ref.invalidate(watchLaunchAccessApplicationProvider(uid)),
              builder: (context, application) {
                if (application == null ||
                    application.status.canEditApplication) {
                  return LaunchAccessApplicationForm(application: application);
                }
                final approved = application.status.unlocksProfileCreation;
                return CatchPageBody.sections([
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
                          onPressed: () =>
                              context.go(Routes.exploreScreen.path),
                        ),
                    ],
                  ),
                ]);
              },
            );
          },
          onRetry: () => ref.invalidate(uidProvider),
        ),
      ),
    );
  }
}

class LaunchAccessLoadingBody extends StatelessWidget {
  const LaunchAccessLoadingBody({super.key});

  @override
  Widget build(BuildContext context) => CatchPageBody.sections([
    CatchSkeleton.textBlock(lines: 2),
    CatchSkeleton.card(height: CatchLayout.controlMdMinHeight),
    const LaunchAccessChoiceSkeleton(rows: 1),
    const LaunchAccessChoiceSkeleton(rows: 2),
    const LaunchAccessChoiceSkeleton(rows: 3),
    CatchStack(
      align: CatchStackAlign.stretch,
      children: [
        for (var index = 0; index < 3; index++)
          CatchSkeleton.card(height: CatchLayout.controlMdMinHeight),
      ],
    ),
  ], lane: CatchPageBodySize.reading);
}

class LaunchAccessChoiceSkeleton extends StatelessWidget {
  const LaunchAccessChoiceSkeleton({super.key, required this.rows});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CatchSkeleton.text(width: CatchLayout.skeletonTextShortWidth),
        gapH10,
        for (var row = 0; row < rows; row++) ...[
          Wrap(
            spacing: CatchSpacing.s2,
            runSpacing: CatchSpacing.s2,
            children: [
              for (final width in const [
                CatchLayout.skeletonTextShortWidth,
                CatchLayout.skeletonTextTitleWidth,
                CatchLayout.skeletonTextShortWidth,
              ])
                CatchSkeleton.box(
                  width: width,
                  height: CatchSpacing.s8,
                  radius: CatchRadius.pill,
                ),
            ],
          ),
          if (row < rows - 1) gapH8,
        ],
      ],
    );
  }
}

class LaunchAccessApplicationForm extends ConsumerStatefulWidget {
  const LaunchAccessApplicationForm({super.key, this.application});

  final LaunchAccessApplication? application;

  @override
  ConsumerState<LaunchAccessApplicationForm> createState() =>
      _LaunchAccessApplicationFormState();
}

class _LaunchAccessApplicationFormState
    extends ConsumerState<LaunchAccessApplicationForm> {
  final _formKey = GlobalKey<FormState>();
  final _inviteCodeController = TextEditingController();
  final _instagramController = TextEditingController();
  final _referralController = TextEditingController();
  final _whyController = TextEditingController();
  bool _seededFromApplication = false;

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

  @override
  void dispose() {
    _inviteCodeController.dispose();
    _instagramController.dispose();
    _referralController.dispose();
    _whyController.dispose();
    super.dispose();
  }

  void _seedFromApplication() {
    final application = widget.application;
    if (_seededFromApplication || application == null) return;
    // A provider may not change while the screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(launchAccessControllerProvider.notifier)
          .seedFromApplication(application);
    });
    _inviteCodeController.text = application.inviteCode ?? '';
    _instagramController.text = application.instagramHandle ?? '';
    _referralController.text = application.referralSource ?? '';
    _whyController.text = application.whyCatch ?? '';
    _seededFromApplication = true;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    LaunchAccessController.submitMutation.run(ref, (tx) async {
      await tx.get(launchAccessControllerProvider.notifier).submit();
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(launchAccessControllerProvider);
    final mutation = ref.watch(LaunchAccessController.submitMutation);
    final selectableCities = defaultCityOptions
        .where((city) => city.profileSelectable)
        .toList(growable: false);
    final selectedCity = selectableCities
        .where((city) => city.effectiveMarketId == draft.city)
        .firstOrNull;

    return Form(
      key: _formKey,
      child: CatchPageBody.sections([
        CatchText(
          context
              .l10n
              .launchAccessLaunchAccessApplicationScreenTextTellUsWhereYou,
          tone: CatchTextTone.secondary,
        ),
        CatchSection(
          children: [
            CatchField<CityOption>.select(
              copy: catchFieldCopy(context.l10n),
              title: context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenTitleCity,
              contract: CatchContractConstraints.accessApplicationDocumentCity,
              contractValueBuilder: (city) => city.effectiveMarketId,
              values: selectableCities,
              value: selectedCity,
              itemLabelBuilder: (city) => city.label,
              hintText: context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenHinttextSelectCity,
              leading: CatchIcon(CatchIcons.city, size: CatchIconSize.md),
              onValidate: (_) => draft.city.trim().isEmpty
                  ? context.l10n.launchAccessValidationChooseCity
                  : null,
              onChanged: (city) {
                final next = city?.effectiveMarketId ?? '';
                LaunchAccessController.submitMutation.reset(ref);
                ref.read(launchAccessControllerProvider.notifier).setCity(next);
              },
            ),
          ],
        ),
        CatchChoiceInput<LaunchAccessRole>.form(
          copy: catchFieldLabelTextCopy(context.l10n),
          label: context
              .l10n
              .launchAccessLaunchAccessApplicationScreenLabelJoiningAs,
          contract: CatchContractConstraints.accessApplicationDocumentRole,
          values: LaunchAccessRole.values,
          selected: {draft.role},
          onChanged: (next) {
            LaunchAccessController.submitMutation.reset(ref);
            ref
                .read(launchAccessControllerProvider.notifier)
                .setRole(next.firstOrNull ?? LaunchAccessRole.member);
          },
          mode: CatchChipMode.single,
          itemLabelBuilder: (value) => value.label,
          contractValueBuilder: (value) => value.name,
        ),
        CatchChoiceInput<LaunchAccessEventType>.form(
          copy: catchFieldLabelTextCopy(context.l10n),
          label: context
              .l10n
              .launchAccessLaunchAccessApplicationScreenLabelEventsYouWouldShow,
          contract:
              CatchContractConstraints.accessApplicationDocumentEventTypes,
          values: LaunchAccessEventType.values,
          selected: draft.eventTypes,
          onValidate: (_) => draft.eventTypes.isEmpty
              ? context.l10n.launchAccessValidationChooseEventType
              : null,
          onChanged: (next) {
            LaunchAccessController.submitMutation.reset(ref);
            ref
                .read(launchAccessControllerProvider.notifier)
                .setEventTypes(next);
          },
          mode: CatchChipMode.multiple,
          itemLabelBuilder: (value) => value.label,
          contractValueBuilder: (value) => value.name,
        ),
        CatchChoiceInput<LaunchAccessAvailabilityWindow>.form(
          copy: catchFieldLabelTextCopy(context.l10n),
          label: context
              .l10n
              .launchAccessLaunchAccessApplicationScreenLabelBestTimes,
          contract: CatchContractConstraints
              .accessApplicationDocumentAvailabilityWindows,
          values: LaunchAccessAvailabilityWindow.values,
          selected: draft.availabilityWindows,
          onValidate: (_) => draft.availabilityWindows.isEmpty
              ? context.l10n.launchAccessValidationChooseTime
              : null,
          onChanged: (next) {
            LaunchAccessController.submitMutation.reset(ref);
            ref
                .read(launchAccessControllerProvider.notifier)
                .setAvailabilityWindows(next);
          },
          mode: CatchChipMode.multiple,
          itemLabelBuilder: (value) => value.label,
          contractValueBuilder: (value) => value.name,
        ),
        CatchSection(
          children: [
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenTitleInviteCode,
              contract:
                  CatchContractConstraints.accessApplicationDocumentInviteCode,
              labelMode: CatchFieldLabelTextMode.optional,
              controller: _inviteCodeController,
              textCapitalization: TextCapitalization.characters,
              leading: CatchIcon(CatchIcons.ticket, size: CatchIconSize.md),
              onChanged: (value) {
                LaunchAccessController.submitMutation.reset(ref);
                ref
                    .read(launchAccessControllerProvider.notifier)
                    .setInviteCode(value);
              },
            ),
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenTitleInstagram,
              contract: CatchContractConstraints
                  .accessApplicationDocumentInstagramHandle,
              labelMode: CatchFieldLabelTextMode.optional,
              controller: _instagramController,
              prefixText: '@',
              textInputAction: TextInputAction.next,
              onChanged: (value) {
                LaunchAccessController.submitMutation.reset(ref);
                ref
                    .read(launchAccessControllerProvider.notifier)
                    .setInstagramHandle(value);
              },
            ),
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenTitleWhoReferredYou,
              contract: CatchContractConstraints
                  .accessApplicationDocumentReferralSource,
              labelMode: CatchFieldLabelTextMode.optional,
              controller: _referralController,
              textCapitalization: TextCapitalization.words,
              onChanged: (value) {
                LaunchAccessController.submitMutation.reset(ref);
                ref
                    .read(launchAccessControllerProvider.notifier)
                    .setReferralSource(value);
              },
            ),
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context
                  .l10n
                  .launchAccessLaunchAccessApplicationScreenTitleWhyDoYouWant,
              // The form needs an answer; the stored document may hold none.
              contract: CatchContractConstraints
                  .accessApplicationDocumentWhyCatch
                  .limits
                  .needed
                  .constraints,
              controller: _whyController,
              maxLines: 4,
              minLines: 3,
              textCapitalization: TextCapitalization.sentences,
              onValidate: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.length < 12) {
                  return context.l10n.launchAccessValidationTellUsMore;
                }
                return null;
              },
              onChanged: (value) {
                LaunchAccessController.submitMutation.reset(ref);
                ref
                    .read(launchAccessControllerProvider.notifier)
                    .setWhyCatch(value);
              },
            ),
          ],
        ),
        if (mutation.hasError)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: mutationErrorMessage(mutation, l10n: context.l10n),
          ),
        CatchButton(
          label: widget.application == null
              ? context
                    .l10n
                    .launchAccessLaunchAccessApplicationScreenLabelSubmitApplication
              : context
                    .l10n
                    .launchAccessLaunchAccessApplicationScreenLabelUpdateApplication,
          onPressed: mutation.isPending ? null : _submit,
          status: (mutation.isPending)
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          fullWidth: true,
        ),
      ], lane: CatchPageBodySize.reading),
    );
  }
}
