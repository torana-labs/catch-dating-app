import 'dart:typed_data';

import 'package:catch_host_app/onboarding/create_organizer_controller.dart';
import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_details_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Setup step two of three, "Check your details". Next creates the page
/// through `CreateOrganizerController.submit`; Back returns to step one.
class HostSetupDetailsScreen extends ConsumerWidget {
  const HostSetupDetailsScreen({
    super.key,
    required this.onPickLogo,
    this.logoBytes,
    this.logoError,
    required this.onCreate,
  });

  final VoidCallback onPickLogo;

  /// The picked logo, shown until it uploads.
  final Uint8List? logoBytes;

  /// Why the last pick brought no logo.
  final String? logoError;

  /// Creates the page from the draft.
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(hostSetupControllerProvider);
    final setup = ref.read(hostSetupControllerProvider.notifier);
    final submit = ref.watch(CreateOrganizerController.submitMutation);
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-setup-details'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.step,
          title: l10n.hostOnboardingDetailsTitle,
          back: CatchTopBarBack(
            label: l10n.hostOnboardingSetupBack,
            onPressed: setup.back,
          ),
          step: CatchTopBarStep(
            index: state.stepNumber,
            total: HostSetupState.stepCount,
            label: l10n.hostOnboardingSetupStep(
              index: state.stepNumber,
              total: HostSetupState.stepCount,
            ),
          ),
        ),
        // What is typed while the page is made would not be on it, so the
        // form waits.
        body: AbsorbPointer(
          absorbing: submit.isPending,
          child: HostSetupDetailsBody(
            state: state,
            onPickLogo: onPickLogo,
            logoBytes: logoBytes,
            logoError: logoError,
            onDescriptionChanged: setup.setDescription,
            onFormatsChanged: setup.setFormats,
            onSignupSourceChanged: setup.setSignupSource,
          ),
        ),
        dock: CatchDock(
          header: submit.hasError
              ? CatchLocalizedErrorBanner.mutation(mutation: submit)
              : null,
          primary: CatchDockAction(
            label: l10n.hostOnboardingSetupNext,
            loading: submit.isPending,
            onPressed: state.detailsComplete ? onCreate : null,
          ),
        ),
      ),
    );
  }
}
