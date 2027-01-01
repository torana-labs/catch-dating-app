import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_screen.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_host_app/onboarding/sign_in_screen.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_organizers/organizers.dart';
import 'package:catch_pages/sign_in/auth_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:riverpod/misc.dart' show Override;

import 'onboarding_fixtures.dart';

/// Sign-in and organiser setup capture fixtures: Lantern Lane Social, a
/// Bandra quiz and supper club, signing in on +91 and starting its page.

const _organizerId = 'lantern-lane';

/// Sign in with the number typed.
Widget hostOnboardingSignInCapture() => const HostSignInScreen(
  initialPhoneNumber: '9000000015',
  animateEntrance: false,
);

List<Override> hostOnboardingSignInOverrides() => [
  authInitialCountryDialCodeProvider.overrideWithValue('+91'),
];

/// The code step, 24 seconds before a new code can be sent.
Widget hostOnboardingCodeCapture() => const HostSignInScreen(
  initialOtpCode: '4819',
  initialResendSeconds: 24,
  animateEntrance: false,
);

List<Override> hostOnboardingCodeOverrides() => [
  authInitialCountryDialCodeProvider.overrideWithValue('+91'),
  authControllerProvider.overrideWith(_CodeStepAuthController.new),
];

/// Setup on [step]: Start your page, details, payouts or Done.
Widget hostOnboardingSetupCapture() =>
    const HostSetupScreen(restoreSavedDraft: false);

///
/// [search] answers what was found for the number, no page by default, and
/// [state] stands in for a setup filled in as far as [step].
List<Override> hostOnboardingSetupOverrides(
  HostSetupStep step, {
  Future<ClaimableOrganizers> Function()? search,
  HostSetupState? state,
  OnboardingPaymentController? payments,
}) => [
  hostClaimableOrganizersProvider.overrideWith(
    (ref) => search?.call() ?? Future.value(ClaimableOrganizers.none),
  ),
  hostSetupControllerProvider.overrideWith(
    () => _SeededSetupController(
      state ??
          onboardingState(
            step: step,
            withDetails: step != HostSetupStep.start,
            organizerId: step.index >= HostSetupStep.payments.index
                ? _organizerId
                : null,
          ),
    ),
  ),
  hostFormPaymentControllerProvider(
    _organizerId,
  ).overrideWith(() => payments ?? OnboardingPaymentController()),
  watchOrganizerProvider(_organizerId).overrideWith(
    (ref) => Stream.value(
      HostOperationsFixtures.primaryOrganizer.copyWith(
        id: _organizerId,
        name: 'Lantern Lane Social',
        publicPage: OrganizerPublicPage.fromJson(const {
          'publishStatus': 'published',
          'indexStatus': 'noindex',
          'canonicalPath': '/lanternlane',
        }),
      ),
    ),
  ),
];

/// The setup states only an account with something found, or nothing read,
/// gets to see.
final hostOnboardingStateCaptures = <ScreenCaptureEntry>[
  for (final (id, step, search, state, payments) in [
    (
      'host_onboarding_search_failed',
      HostSetupStep.start,
      () async => throw _offline,
      _emptySetup(),
      null,
    ),
    (
      'host_onboarding_found',
      HostSetupStep.start,
      () async =>
          const ClaimableOrganizers(enabled: true, candidates: [_found]),
      _emptySetup(),
      null,
    ),
    (
      'host_onboarding_claim',
      HostSetupStep.start,
      null,
      _emptySetup(const HostSetupClaim(organizer: _found)),
      null,
    ),
    (
      'host_onboarding_claim_sent',
      HostSetupStep.start,
      null,
      _emptySetup(
        const HostSetupClaim(organizer: _found, requestId: 'claim-1'),
      ),
      null,
    ),
    (
      'host_onboarding_payments_error',
      HostSetupStep.payments,
      null,
      null,
      OnboardingPaymentController(failures: [_offline]),
    ),
  ])
    ScreenCaptureEntry(
      id: id,
      routeIds: const <String>['hostCreateOrganizerScreen'],
      device: CaptureDevice.claudePhone390,
      disableAnimations: true,
      providerOverrides: hostOnboardingSetupOverrides(
        step,
        search: search,
        state: state,
        payments: payments,
      ),
      builder: (context) => hostOnboardingSetupCapture(),
    ),
];

const _offline = NetworkException('unavailable', 'Offline');

HostSetupState _emptySetup([HostSetupClaim claim = const HostSetupClaim()]) =>
    HostSetupState(
      draft: OrganizerDraft(savedAt: onboardingNow),
      claim: claim,
    );

const _found = ClaimableOrganizer(
  organizerId: _organizerId,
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

class _CodeStepAuthController extends AuthController {
  @override
  AuthScreenState build() => const AuthScreenState(
    phoneNumber: '9000000015',
    verificationId: 'capture',
    step: AuthStep.otp,
  );
}

class _SeededSetupController extends HostSetupController {
  _SeededSetupController(this._seed);

  final HostSetupState _seed;

  @override
  HostSetupState build() => _seed;
}

/// Payouts with nothing connected, after as many reads failed as there are
/// [failures].
class OnboardingPaymentController extends HostFormPaymentController {
  OnboardingPaymentController({
    this.failures = const [],
    this.connections = const [],
  });

  final List<Object> failures;
  final List<HostFormPaymentConnection> connections;
  int _reads = 0;

  /// What was asked of the provider's sign-in.
  final asked = <String>[];

  @override
  Future<HostFormPaymentSetupState> build(String organizerId) async {
    _reads++;
    if (_reads <= failures.length) throw failures[_reads - 1];
    return HostFormPaymentSetupState(
      setup: HostFormPaymentSetup(available: true, connections: connections),
    );
  }

  @override
  Future<void> connect() async {
    asked.add('connect');
    state = AsyncData(
      HostFormPaymentSetupState(setup: state.requireValue.setup, pending: true),
    );
  }

  @override
  Future<void> reconnect() async => asked.add('reconnect');
}
