import 'dart:async';

import 'package:catch_host_app/onboarding/create_organizer_controller.dart';
import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_signup_source.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

import '../support/onboarding/onboarding_captures.dart';
import '../support/onboarding/onboarding_fixtures.dart';

const _offline = NetworkException('unavailable', 'offline');

void main() {
  testWidgets('a page that could not be made says so over Next, until the '
      'next try', (tester) async {
    final tries = <Completer<CreatedOrganizer>>[];
    await _pump(
      tester,
      hostOnboardingSetupOverrides(HostSetupStep.details),
      create: () {
        tries.add(Completer());
        return tries.last.future;
      },
    );

    await tester.tap(find.text('Next'));
    await tester.pump();
    // While it is made, nothing typed or pressed is lost or sent twice.
    await tester.tap(find.text('Social runs'), warnIfMissed: false);
    tries.single.completeError(_offline);
    await pumpFeatureUi(tester);
    final failure = find.textContaining('Something went wrong');
    expect(failure, findsOneWidget);
    expect(
      tester.getBottomLeft(failure).dy,
      lessThan(tester.getTopLeft(find.text('Next')).dy),
    );
    expect(find.text('Check your details'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(failure, findsNothing);
    tries.last.complete((organizerId: 'lantern-lane', logoMissing: true));
    await pumpFeatureUi(tester);

    // The page exists without its logo, and the next step keeps saying so.
    expect(find.text('Getting paid'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.textContaining('the logo wasn’t added'), findsOneWidget);
  });

  testWidgets('getting paid connects the provider, or is skipped', (
    tester,
  ) async {
    final payments = OnboardingPaymentController();
    await _pump(
      tester,
      hostOnboardingSetupOverrides(HostSetupStep.payments, payments: payments),
    );

    await tester.tap(find.text('Connect Razorpay'));
    await pumpFeatureUi(tester);
    expect(payments.connects, 1);

    await tester.tap(find.text('Skip for now'));
    await pumpFeatureUi(tester);
    expect(find.text('Lantern Lane Social is yours.'), findsOneWidget);
  });

  testWidgets('connections that cannot be read offer another try, and stop '
      'nobody', (tester) async {
    final payments = OnboardingPaymentController(failures: [_offline]);
    await _pump(
      tester,
      hostOnboardingSetupOverrides(HostSetupStep.payments, payments: payments),
    );

    expect(find.text('Connect Razorpay'), findsNothing);
    expect(find.text('Finish'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Connect Razorpay'), findsOneWidget);
  });

  testWidgets('a claim sent while the host went back still shows as sent', (
    tester,
  ) async {
    await _pump(tester, hostOnboardingSetupOverrides(HostSetupStep.start));
    final container = ProviderScope.containerOf(
      tester.element(find.text('Start your page')),
    );
    const page = ClaimableOrganizer(
      organizerId: 'lantern-lane',
      prefill: ClaimableOrganizerPrefill(name: 'Lantern Lane Social'),
    );
    container.read(hostSetupControllerProvider.notifier)
      ..chooseClaim(page)
      ..cancelClaim()
      ..claimSent('claim-1', page);
    await pumpFeatureUi(tester);

    expect(find.text('Claim sent'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  List<Override> overrides, {
  Future<CreatedOrganizer> Function()? create,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appClockProvider.overrideWithValue(
          AppClock.custom(() => onboardingNow),
        ),
        if (create != null)
          createOrganizerControllerProvider.overrideWith(
            () => _CreateController(create),
          ),
        ...overrides,
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: hostOnboardingSetupCapture(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

class _CreateController extends CreateOrganizerController {
  _CreateController(this._create);

  final Future<CreatedOrganizer> Function() _create;

  @override
  Future<CreatedOrganizer> submit({
    required String name,
    required String location,
    required String area,
    required String description,
    OrganizerType organizerType = OrganizerType.club,
    String? instagramHandle,
    String? phoneNumber,
    String? email,
    OrganizerHostDefaults hostDefaults = const OrganizerHostDefaults(),
    XFile? profileImage,
    OrganizerSignupSource? signupSource,
  }) => _create();
}
