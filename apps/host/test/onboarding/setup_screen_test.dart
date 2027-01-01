import 'dart:async';

import 'package:catch_forms/domain/forms/host_form_payment.dart';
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
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

import '../support/onboarding/onboarding_captures.dart';
import '../support/onboarding/onboarding_fixtures.dart';
import '../ui_captures/entries/host_onboarding_states.dart';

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
    // While it is made nothing is changed or sent twice, and going back
    // leads to a step that waits too.
    await tester.tapAt(tester.getCenter(find.text('Social runs')));
    await tester.tapAt(tester.getCenter(find.text('Next')));
    expect(_setup(tester).formats, isNot(contains(HostSetupFormat.run)));
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.text('Next')));
    await tester.pump();
    expect(find.text('Start your page'), findsOneWidget);
    expect(tries, hasLength(1));
    tries.single.completeError(_offline);
    await pumpFeatureUi(tester);
    expect(find.textContaining('Something went wrong'), findsOneWidget);
    await tester.tap(find.text('Next'));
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
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));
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

    final connect = find.byKey(const ValueKey<String>('host-setup-connect'));
    await tester.tap(connect);
    await tester.pump();
    await tester.tapAt(tester.getCenter(connect));
    expect(payments.asked, ['connect']);

    // Nobody has to wait for the provider.

    await tester.tap(find.text('Skip for now'));
    await pumpFeatureUi(tester);
    expect(find.text('Lantern Lane Social is yours.'), findsOneWidget);
  });

  testWidgets('a connection that stopped working is connected again', (
    tester,
  ) async {
    final payments = OnboardingPaymentController(
      connections: [
        const HostFormPaymentConnection(
          connectionId: 'old',
          status: HostFormPaymentConnectionStatus.needsAttention,
          mode: HostFormPaymentMode.live,
          accountId: 'acc-1',
          webhookVerified: false,
        ),
      ],
    );
    await _pump(
      tester,
      hostOnboardingSetupOverrides(HostSetupStep.payments, payments: payments),
    );

    await tester.tap(find.text('Reconnect Razorpay'));
    await tester.pump();
    expect(payments.asked, ['reconnect']);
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

  testWidgets('going back while a claim is sent leads to pages that wait, and '
      'its answer still shows', (tester) async {
    final answer = Completer<String>();
    await _pump(
      tester,
      hostOnboardingStateCaptures
          .firstWhere((capture) => capture.id == 'host_onboarding_found')
          .providerOverrides
          .cast<Override>()
          .toList(),
      claim: () => answer.future,
    );

    final found = find.widgetWithText(CatchPersonRow, 'Lantern Lane Social');
    await tester.tap(found);
    await pumpFeatureUi(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.text('Claim your page')),
    );
    container.read(hostSetupControllerProvider.notifier)
      ..setClaimantName('Riya Kapoor')
      ..setClaimRole(OrganizerClaimRole.owner);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Send claim'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(found));
    await tester.pump();
    expect(find.text('Is this you?'), findsOneWidget);

    answer.complete('claim-1');
    await pumpFeatureUi(tester);
    expect(find.text('Claim sent'), findsOneWidget);
  });

  testWidgets('a claim that failed says so over Send claim', (tester) async {
    await _pump(
      tester,
      hostOnboardingStateCaptures
          .firstWhere((capture) => capture.id == 'host_onboarding_claim')
          .providerOverrides
          .cast<Override>()
          .toList(),
      claim: () async => throw _offline,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.text('Claim your page')),
    );
    container.read(hostSetupControllerProvider.notifier)
      ..setClaimantName('Riya Kapoor')
      ..setClaimRole(OrganizerClaimRole.owner);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Send claim'));
    await pumpFeatureUi(tester);

    expect(find.textContaining('Something went wrong'), findsOneWidget);
    expect(find.text('Send claim'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  List<Override> overrides, {
  Future<CreatedOrganizer> Function()? create,
  Future<String> Function()? claim,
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
        if (claim != null)
          hostOrganizerClaimControllerProvider.overrideWith(
            () => _ClaimController(claim),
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

HostSetupState _setup(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(CatchDock)),
).read(hostSetupControllerProvider);

class _ClaimController extends HostOrganizerClaimController {
  _ClaimController(this._claim);

  final Future<String> Function() _claim;

  @override
  Future<String> request({
    required String organizerId,
    required String claimantName,
    required OrganizerClaimRole role,
  }) => _claim();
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
