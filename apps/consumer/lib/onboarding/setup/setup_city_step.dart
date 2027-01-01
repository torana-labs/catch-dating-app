import 'package:catch_consumer_app/onboarding/onboarding_form_keys.dart';
import 'package:catch_consumer_app/onboarding/setup/setup_city_step_state.dart';
import 'package:catch_consumer_app/onboarding/shared/setup_step_screen.dart';
import 'package:catch_discovery/data/city_repository.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/onboarding/onboarding_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Setup step 4: where you are, and the two messages worth getting. Its
/// action writes the profile, which ends setup.
class SetupCityStepBody extends ConsumerStatefulWidget {
  const SetupCityStepBody({super.key, required this.frame});

  final SetupStepFrame frame;

  @override
  ConsumerState<SetupCityStepBody> createState() => _SetupCityStepBodyState();
}

class _SetupCityStepBodyState extends ConsumerState<SetupCityStepBody> {
  bool _somewhereElse = false;

  void _pick(String? marketId) {
    ref.read(onboardingControllerProvider.notifier)
      ..clearSaveProfileErrorIfIdle()
      ..setCity(marketId);
    setState(() => _somewhereElse = marketId == null);
  }

  void _finish({required bool skip}) {
    if (ref.read(OnboardingController.saveProfileMutation).isPending) return;
    if (skip) ref.read(onboardingControllerProvider.notifier).setCity(null);
    // The mutation retains failures for the inline error banner and retry.
    OnboardingController.saveProfileMutation.run(ref, (tx) async {
      await tx.get(onboardingControllerProvider.notifier).saveProfile();
    }).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final mutation = ref.watch(OnboardingController.saveProfileMutation);
    final draft = ref.watch(
      onboardingControllerProvider.select((data) => data.profileDraft),
    );
    // The bundled launch cities stand in until the live list answers, and
    // when it cannot be read, so the step never blocks on it.
    final liveCities =
        catchAsyncStateFromAsyncValue(ref.watch(cityListProvider)).value ??
        launchedDefaultCityData;
    final l10n = context.l10n;
    final state = SetupCityState.from(
      liveCities: liveCities,
      selectedMarketId: draft.city,
      somewhereElse: _somewhereElse,
      ticketReminders: draft.ticketReminders,
      followedOrganizerUpdates: draft.followedOrganizerUpdates,
      isSaving: mutation.isPending,
      saveErrorMessage: mutation.hasError
          ? mutationErrorMessage(mutation, l10n: l10n)
          : null,
    );
    // What is being saved is fixed, so a tap now would be lost.
    final saving = state.isSaving;
    final controller = ref.read(onboardingControllerProvider.notifier);

    return SetupStepScreen(
      frame: widget.frame,
      dock: CatchDock(
        primary: CatchDockAction(
          key: OnboardingFormKeys.next,
          label: !state.hasPick
              ? l10n.onboardingSetupCityActionPick
              : state.pickIsLive
              ? l10n.onboardingSetupCityActionShowWhatsOn
              : l10n.onboardingSetupCityActionTellMe,
          loading: state.isSaving,
          onPressed: state.canSubmit ? () => _finish(skip: false) : null,
        ),
        secondary: CatchDockAction(
          key: OnboardingFormKeys.skip,
          label: l10n.onboardingSetupActionSkip,
          onPressed: () {
            if (!saving) _finish(skip: true);
          },
        ),
      ),
      children: [
        for (final (label, options, last) in [
          (l10n.onboardingSetupCityOpen, state.open, state.soon.isEmpty),
          (l10n.onboardingSetupCityLaunchingSoon, state.soon, true),
        ])
          if (options.isNotEmpty)
            CatchControlField(
              label: label,
              child: CatchStack(
                gap: CatchStackGap.g8,
                align: CatchStackAlign.stretch,
                children: [
                  for (final option in options)
                    CatchChoiceTile(
                      variant: CatchChoiceTileVariant.row,
                      title: option.label,
                      contract:
                          CatchContractConstraints.updateUserProfilePatchCity,
                      contractValue: option.marketId,
                      selected: state.selected == option,
                      onTap: () {
                        if (!saving) _pick(option.marketId);
                      },
                    ),
                  if (last)
                    CatchChoiceTile(
                      variant: CatchChoiceTileVariant.row,
                      title: l10n.onboardingSetupCitySomewhereElse,
                      subtitle: l10n.onboardingSetupCitySomewhereElseNote,
                      contractExemption:
                          'Somewhere else clears the city field.',
                      selected: state.somewhereElse,
                      onTap: () {
                        if (!saving) _pick(null);
                      },
                    ),
                ],
              ),
            ),
        CatchControlField(
          label: l10n.onboardingSetupCityMessages,
          child: CatchSection(
            children: [
              CatchSettingRow(
                key: OnboardingFormKeys.ticketReminders,
                contract: CatchContractConstraints
                    .updateUserProfilePatchPrefsEventReminders,
                title: l10n.onboardingSetupCityRemindersTitle,
                support: l10n.onboardingSetupCityRemindersBody,
                value: state.ticketReminders,
                onChanged: (on) {
                  if (!saving) controller.setTicketReminders(on);
                },
              ),
              CatchSettingRow(
                key: OnboardingFormKeys.followedOrganizerUpdates,
                contract: CatchContractConstraints
                    .updateUserProfilePatchPrefsOrganizerUpdates,
                title: l10n.onboardingSetupCityFollowTitle,
                support: l10n.onboardingSetupCityFollowBody,
                value: state.followedOrganizerUpdates,
                onChanged: (on) {
                  if (!saving) controller.setFollowedOrganizerUpdates(on);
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
