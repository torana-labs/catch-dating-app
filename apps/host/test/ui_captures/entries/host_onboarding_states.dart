// The setup states only an account with something found, or nothing read, gets
// to see.

import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/onboarding/onboarding_captures.dart';
import '../../support/onboarding/onboarding_fixtures.dart';

const _offline = NetworkException('unavailable', 'Offline');

HostSetupState _emptySetup([HostSetupClaim claim = const HostSetupClaim()]) =>
    HostSetupState(
      draft: OrganizerDraft(savedAt: onboardingNow),
      claim: claim,
    );

const _found = ClaimableOrganizer(
  organizerId: onboardingOrganizerId,
  sources: [ClaimableOrganizerSource.publicPage],
  prefill: ClaimableOrganizerPrefill(
    name: 'Lantern Lane Social',
    cityName: 'Mumbai',
    categoryLabel: 'Quiz nights',
  ),
  filled: [ClaimableOrganizerField.name, ClaimableOrganizerField.city],
  missing: [
    ClaimableOrganizerField.description,
    ClaimableOrganizerField.photo,
    ClaimableOrganizerField.instagramHandle,
  ],
);

final hostOnboardingStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_onboarding_search_failed',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostOnboardingSetupOverrides(
      HostSetupStep.start,
      search: () async => throw _offline,
      state: _emptySetup(),
    ),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_found',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostOnboardingSetupOverrides(
      HostSetupStep.start,
      search: () async =>
          const ClaimableOrganizers(enabled: true, candidates: [_found]),
      state: _emptySetup(),
    ),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_claim',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostOnboardingSetupOverrides(
      HostSetupStep.start,
      state: _emptySetup(const HostSetupClaim(organizer: _found)),
    ),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_claim_sent',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostOnboardingSetupOverrides(
      HostSetupStep.start,
      state: _emptySetup(
        const HostSetupClaim(organizer: _found, requestId: 'claim-1'),
      ),
    ),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_onboarding_payments_error',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: hostOnboardingSetupOverrides(
      HostSetupStep.payments,
      payments: OnboardingPaymentController(failures: [_offline]),
    ),
    builder: (context) => hostOnboardingSetupCapture(),
  ),
];
