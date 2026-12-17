import 'package:catch_consumer_app/home/dashboard_home_body.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_dating_app/pages/sign_in/auth_form_keys.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/app_shell/app_shell_test_binding.dart';
import 'package:catch_test_support/app_shell/app_shell_workflow_steps.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/onboarding_test_helpers.dart'
    as onboarding_helpers;
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/consumer_app_shell.dart';

void main() {
  ensureAppShellTestBinding();

  testWidgets('unauthenticated launch opens public Explore discovery', (
    tester,
  ) async {
    final organizer = organizer_helpers.buildOrganizer();

    await pumpCatchAppShell(
      tester,
      initialRoute: Routes.exploreScreen.path,
      overrides: appShellTestOverrides(
        uid: null,
        user: null,
        organizers: [organizer],
      ),
    );

    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Profile'), findsNothing);
  });

  testWidgets('phone auth route sends and verifies an OTP', (tester) async {
    final organizer = organizer_helpers.buildOrganizer();
    final authRepository = onboarding_helpers.FakeAuthRepository()
      ..onVerifyPhoneNumber =
          ({
            required codeSent,
            required verificationCompleted,
            required verificationFailed,
            required codeAutoRetrievalTimeout,
          }) {
            codeSent('verification-id', null);
          };

    await pumpCatchAppShell(
      tester,
      initialRoute: Routes.exploreScreen.path,
      overrides: appShellTestOverrides(
        uid: null,
        user: null,
        organizers: [organizer],
        authRepository: authRepository,
      ),
    );

    await tapOrganizerCard(tester, organizer);
    await pumpAppShellFrames(tester);
    await tapCatchButton(tester, 'Sign in to follow');

    await tester.enterText(find.byKey(AuthFormKeys.phoneField), '9876543210');
    // Send code turns on once the screen rebuilds with a plausible number.
    await pumpAppShellFrames(tester);
    await tester.ensureVisible(find.byKey(AuthFormKeys.sendCode));
    await tester.pump();
    await tester.tap(find.byKey(AuthFormKeys.sendCode));
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(authRepository.verifyPhoneNumberCallCount, 1);
    expect(authRepository.verifiedPhoneNumber, '+19876543210');
    expect(find.byKey(AuthFormKeys.otpField), findsOneWidget);

    await tester.enterText(find.byKey(AuthFormKeys.otpField), '123456');
    await flushAppShellCallbacks(tester);
    await pumpAppShellFrames(tester);

    expect(authRepository.otpVerificationId, 'verification-id');
    expect(authRepository.otpSmsCode, '123456');
  });

  testWidgets(
    'authenticated shell initializes push messaging and crash context',
    (tester) async {
      final user = buildSocialReadyUser(name: 'Suvrat Garg');
      final fcmService = RecordingFcmService();
      final crashReporter = RecordingCrashReporter();
      final errorLogger = ErrorLogger(
        crashReporter: crashReporter,
        shouldReportErrors: true,
      );

      await pumpCatchAppShell(
        tester,
        overrides: appShellTestOverrides(
          uid: user.uid,
          user: user,
          errorLogger: errorLogger,
          fcmService: fcmService,
          initializeFcm: true,
        ),
      );
      await pumpAppShellFrames(tester);

      expect(fcmService.initializedUids, [user.uid]);
      expect(crashReporter.customKeys['user_id'], user.uid);
    },
  );

  testWidgets('booking-ready incomplete profiles can enter the app shell', (
    tester,
  ) async {
    final user = buildBookingReadyIncompleteUser(name: 'Suvrat Garg');

    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(uid: user.uid, user: user),
    );

    expect(
      find.byKey(DashboardHomeBody.actionKey('findEvent')),
      findsOneWidget,
    );
    expect(find.byKey(AppShellKeys.navigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('authenticated shell loads the four primary feature tabs', (
    tester,
  ) async {
    final user = buildSocialReadyUser(name: 'Suvrat Garg');
    final joinedOrganizer = organizer_helpers.buildOrganizer(
      nextEventLabel: 'Sat 6:30 AM',
    );
    final nextRun = event_helpers.buildEvent(
      id: 'run-1',
      organizerId: joinedOrganizer.id,
      startTime: DateTime.now().add(const Duration(hours: 3)),
      bookedCount: 1,
    );
    await pumpCatchAppShell(
      tester,
      overrides: appShellTestOverrides(
        uid: user.uid,
        user: user,
        organizers: [joinedOrganizer],
        joinedOrganizerIds: {joinedOrganizer.id},
        signedUpEvents: [nextRun],
      ),
    );
    await pumpAppShellFrames(tester);

    expect(
      find.byKey(const ValueKey<String>('dashboard-home-next')),
      findsOneWidget,
    );

    await openAppTab(tester, 'Explore');
    expect(find.text('Explore'), findsWidgets);

    await openAppTab(tester, 'Chats');
    // Chats opens on People; Groups is the other view of the switcher.
    expect(find.text('Chats'), findsWidgets);
    expect(find.text('No messages yet'), findsOneWidget);
    await tester.tap(find.text('Groups'));
    await pumpAppShellFrames(tester);
    expect(find.text('No event groups yet'), findsOneWidget);

    await openAppTab(tester, 'You');
    expect(find.text('Your plans'), findsOneWidget);
  });
}
