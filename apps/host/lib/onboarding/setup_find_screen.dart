import 'package:catch_host_app/onboarding/create_organizer_controller.dart';
import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_claim_body.dart';
import 'package:catch_host_app/onboarding/setup_find_body.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Setup step one of three. When Catch found a page for the number it first
/// asks "Is this you?": "This is me" opens the claim form and, once sent,
/// review. Otherwise, or after "None of these", it is "Start your page": the
/// name and where the page runs. Next moves to the details; Back leaves
/// setup.
class HostSetupFindScreen extends ConsumerWidget {
  const HostSetupFindScreen({
    super.key,
    required this.onClose,
    required this.onNext,
    this.candidates = const [],
    this.searchError,
    this.onRetrySearch,
    this.onSendClaim,
    this.onVerifyClaim,
  });

  final VoidCallback onClose;

  /// Saves the draft and moves on.
  final VoidCallback onNext;

  /// The pages found for the number; empty while the read is off.
  final List<ClaimableOrganizer> candidates;

  /// Why the search for this person's page failed; null when it answered.
  final Object? searchError;
  final VoidCallback? onRetrySearch;

  /// Sends the claim the form holds.
  final VoidCallback? onSendClaim;

  /// Opens the website's instant claim check for the claimed page.
  final VoidCallback? onVerifyClaim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(hostSetupControllerProvider);
    final setup = ref.read(hostSetupControllerProvider.notifier);
    final send = ref.watch(HostOrganizerClaimController.requestMutation);
    // Back from step two while the page is still being made.
    final create = ref.watch(CreateOrganizerController.submitMutation);
    final claim = state.claim;
    final claimed = claim.organizer;
    final phase = switch (claimed) {
      final _? when claim.sent => _Phase.sent,
      _? => _Phase.form,
      null
          when candidates.isNotEmpty &&
              !claim.dismissed &&
              state.draft.isEmpty =>
        _Phase.found,
      null => _Phase.start,
    };
    final step = CatchTopBarStep(
      index: state.stepNumber,
      total: HostSetupState.stepCount,
      label: l10n.hostOnboardingSetupStep(
        index: state.stepNumber,
        total: HostSetupState.stepCount,
      ),
    );
    return CatchRoot(
      // The claim sent is setup's closing moment, as setup done is.
      register: phase == _Phase.sent ? CatchRegister.app : null,
      child: CatchScreen(
        key: ValueKey<String>(switch (phase) {
          _Phase.start => 'host-setup-find',
          _Phase.found => 'host-setup-found',
          _Phase.form => 'host-setup-claim',
          _Phase.sent => 'host-setup-claim-sent',
        }),
        topBar: phase == _Phase.sent
            ? CatchTopBar(
                variant: CatchTopBarVariant.moment,
                back: CatchTopBarBack(
                  label: l10n.hostOnboardingClaimDone,
                  close: true,
                  onPressed: onClose,
                ),
              )
            : CatchTopBar(
                variant: CatchTopBarVariant.step,
                title: switch (phase) {
                  _Phase.found => l10n.hostOnboardingFoundTitle,
                  _Phase.form => l10n.hostOnboardingClaimTitle,
                  _ => l10n.hostOnboardingStartTitle,
                },
                back: CatchTopBarBack(
                  label: l10n.hostOnboardingSetupBack,
                  onPressed: phase == _Phase.form ? setup.cancelClaim : onClose,
                ),
                step: step,
              ),
        // What is typed or picked while the page is made or a claim is sent would
        // be lost, so the step waits; the page still scrolls and goes back.
        body: AbsorbPointer(
          absorbing: send.isPending || create.isPending,
          child: switch (phase) {
            _Phase.start => HostSetupFindBody(
              state: state,
              searchError: searchError,
              onRetrySearch: onRetrySearch,
              cities: hostCityOptions,
              onNameChanged: setup.setName,
              onCityChanged: setup.setCity,
              onAreaChanged: setup.setArea,
            ),
            _Phase.found => HostSetupFoundBody(
              candidates: candidates,
              onClaim: (organizer) {
                // A failed claim for another page is not this one's.
                HostOrganizerClaimController.requestMutation.reset(ref);
                setup.chooseClaim(organizer);
              },
              onNotMe: setup.dismissClaim,
            ),
            _Phase.form => HostSetupClaimFormBody(
              organizer: claimed!,
              claimantName: claim.claimantName,
              role: claim.role,
              onNameChanged: setup.setClaimantName,
              onRoleChanged: setup.setClaimRole,
            ),
            _Phase.sent => HostSetupClaimSentBody(
              organizer: claimed!,
              onVerify: onVerifyClaim ?? () {},
            ),
          },
        ),
        dock: switch (phase) {
          _Phase.start => CatchDock(
            header: create.hasError
                ? CatchLocalizedErrorBanner.mutation(mutation: create)
                : null,
            primary: CatchDockAction(
              label: l10n.hostOnboardingSetupNext,
              loading: create.isPending,
              onPressed: state.startComplete ? onNext : null,
            ),
          ),
          _Phase.found => null,
          _Phase.form => CatchDock(
            header: send.hasError
                ? CatchLocalizedErrorBanner.mutation(mutation: send)
                : null,
            primary: CatchDockAction(
              label: l10n.hostOnboardingClaimSend,
              loading: send.isPending,
              onPressed: claim.canSend ? onSendClaim : null,
            ),
          ),
          _Phase.sent => CatchDock(
            primary: CatchDockAction(
              label: l10n.hostOnboardingClaimDone,
              onPressed: onClose,
            ),
          ),
        },
      ),
    );
  }
}

/// Which part of step one shows.
enum _Phase { start, found, form, sent }
