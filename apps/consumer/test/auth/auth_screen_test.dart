import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/auth/auth_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_pages/sign_in/auth_controller.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_pages/sign_in/sign_in_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> pumpAuthScreen(
  WidgetTester tester, {
  required ProviderContainer container,
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1,
  double keyboardInset = 0,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardInset),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: const AuthScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(SignInBody.entranceDuration);
}

void main() {
  group('AuthScreen', () {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('large text keeps auth usable in ${theme.name}', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 700);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final repository = FakeAuthRepository()
          ..onVerifyPhoneNumber =
              ({
                required verificationCompleted,
                required verificationFailed,
                required codeSent,
                required codeAutoRetrievalTimeout,
              }) => codeSent('large-text-verification', 11);
        final container = _authControllerContainer(repository);
        addTearDown(repository.dispose);
        addTearDown(container.dispose);
        await pumpAuthScreen(
          tester,
          container: container,
          themeMode: theme,
          textScale: 2,
          keyboardInset: 260,
        );
        await tester.pump(CatchMotion.authContentEntrance);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(AuthFormKeys.phoneField));
        await tester.enterText(
          find.descendant(
            of: find.byKey(AuthFormKeys.phoneField),
            matching: find.byType(EditableText),
          ),
          '9999999999',
        );
        await tester.pump();
        await tester.ensureVisible(find.byKey(AuthFormKeys.sendCode));
        await tester.pump();
        await tester.tap(find.byKey(AuthFormKeys.sendCode));
        await pumpFeatureUi(tester);
        expect(container.read(authControllerProvider).step, AuthStep.otp);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(AuthFormKeys.changeNumber));
        await tester.pump();
        await tester.tap(find.byKey(AuthFormKeys.changeNumber));
        await pumpFeatureUi(tester);
        expect(container.read(authControllerProvider).step, AuthStep.phone);
        expect(find.text('+91'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('starts on phone entry view', (tester) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      expect(find.byType(CatchScreen), findsOneWidget);
      expect(find.byType(CatchTopBar), findsNothing);
      expect(find.byType(CatchWordmark), findsOneWidget);
      expect(find.text('Look around first'), findsOneWidget);
      // The Host app's two sentences about itself stay out of the guest app.
      expect(find.byKey(AuthFormKeys.hostPitch), findsNothing);
      expect(find.byKey(AuthFormKeys.sendCode), findsOneWidget);
      expect(find.byType(PhoneNumberField), findsOneWidget);
      expect(find.text('Your mobile number'), findsOneWidget);
      expect(
        find.text(
          'We’ll text you a code. New here? The same code creates your '
          'account.',
        ),
        findsOneWidget,
      );
      expect(find.text('Send code'), findsOneWidget);
    });

    testWidgets('Look around first goes back to the screen before', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => CatchButton(
                label: 'Sign in to follow',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Sign in to follow'));
      await pumpFeatureUi(tester);
      expect(find.byType(AuthScreen), findsOneWidget);

      await tester.tap(find.byKey(AuthFormKeys.headerAction));
      await pumpFeatureUi(tester);
      expect(find.byType(AuthScreen), findsNothing);
      expect(find.text('Sign in to follow'), findsOneWidget);
    });

    testWidgets('Look around first opens Explore when sign-in came first', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: Routes.authScreen.path,
        routes: [
          GoRoute(
            path: Routes.authScreen.path,
            builder: (context, state) => const AuthScreen(),
          ),
          GoRoute(
            path: Routes.exploreScreen.path,
            builder: (context, state) => const CatchText('Explore'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await pumpFeatureUi(tester);

      await tester.tap(find.byKey(AuthFormKeys.headerAction));
      await pumpFeatureUi(tester);
      expect(find.text('Explore'), findsOneWidget);
    });

    testWidgets('sign-up carries the terms line and no separate ad notice', (
      tester,
    ) async {
      AppConfig.overrideLegalUrlDefinesForTesting(const {
        'CATCH_PRIVACY_POLICY_URL': 'https://catch.example/privacy/',
        'CATCH_TERMS_URL': 'https://catch.example/terms/',
      });
      addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
      final repository = FakeAuthRepository();
      final opened = <Uri>[];
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          authInitialCountryDialCodeProvider.overrideWithValue('+91'),
          externalUrlLauncherProvider.overrideWithValue((
            uri, {
            mode = LaunchMode.platformDefault,
          }) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      final legal = find.text(
        'By continuing you agree to ${Brand.name}’s Terms and Privacy policy.',
        findRichText: true,
      );
      expect(legal, findsOneWidget);
      expect(find.textContaining('Google and Meta'), findsNothing);
      await tester.ensureVisible(legal);
      for (final label in ['Terms', 'Privacy policy']) {
        await tester.tapOnText(find.textRange.ofSubstring(label));
        await tester.pump();
      }
      expect(opened, [
        Uri.parse('https://catch.example/terms/'),
        Uri.parse('https://catch.example/privacy/'),
      ]);
    });

    testWidgets('defaults the country picker to India', (tester) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      expect(find.text('+91'), findsOneWidget);
    });

    testWidgets('uses the locale-derived country picker default', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(
        repository,
        defaultCountryCode: '+61',
      );
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      expect(find.text('+61'), findsOneWidget);
    });

    testWidgets('country list opens in English, at night', (tester) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      // The screen and the sheet both follow the phone's own setting.
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpAuthScreen(
        tester,
        container: container,
        themeMode: ThemeMode.dark,
      );

      await tester.tap(find.byType(CatchFieldCountryCodePicker));
      await pumpFeatureUi(tester);

      expect(find.text('Country code'), findsOneWidget);
      expect(find.text('India (+91)'), findsOneWidget);
      expect(find.text('Nepal (+977)'), findsOneWidget);
      expect(
        Theme.of(
          tester.element(find.byType(CatchSearchSheet<String>)),
        ).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('switch between phone and OTP views', (tester) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      expect(find.byKey(AuthFormKeys.phoneField), findsOneWidget);

      container.read(authControllerProvider.notifier).goToStep(AuthStep.otp);
      await pumpFeatureUi(tester);

      expect(find.byKey(AuthFormKeys.otpField), findsOneWidget);
      expect(find.byKey(AuthFormKeys.phoneField), findsNothing);
      expect(find.byKey(AuthFormKeys.sendCode), findsNothing);
    });

    testWidgets('change number returns to phone step', (tester) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      container.read(authControllerProvider.notifier).goToStep(AuthStep.otp);
      await pumpAuthScreen(tester, container: container);

      await tester.tap(find.byKey(AuthFormKeys.changeNumber));
      await tester.pump();

      expect(container.read(authControllerProvider).step, AuthStep.phone);
    });

    testWidgets('phone form sends OTP through the controller', (tester) async {
      final repository = FakeAuthRepository()
        ..onVerifyPhoneNumber =
            ({
              required verificationCompleted,
              required verificationFailed,
              required codeSent,
              required codeAutoRetrievalTimeout,
            }) {
              codeSent('verification-id', 11);
            };
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      await tester.enterText(
        find.descendant(
          of: find.byKey(AuthFormKeys.phoneField),
          matching: find.byType(EditableText),
        ),
        '9999999999',
      );
      await tester.pump();
      await tester.tap(find.byKey(AuthFormKeys.sendCode));
      await tester.pump();
      await tester.pump();

      expect(repository.verifiedPhoneNumber, '+919999999999');
      expect(container.read(authControllerProvider).step, AuthStep.otp);
      await pumpFeatureUi(tester);
      expect(find.byKey(AuthFormKeys.otpField), findsOneWidget);
      expect(find.textContaining('Sent by text. Resend in'), findsOneWidget);
    });

    testWidgets(
      'phone form freezes request inputs and ignores duplicate sends',
      (tester) async {
        final requestGate = Completer<void>();
        final repository = FakeAuthRepository()
          ..onVerifyPhoneNumber =
              ({
                required verificationCompleted,
                required verificationFailed,
                required codeSent,
                required codeAutoRetrievalTimeout,
              }) async {
                await requestGate.future;
                codeSent('verification-id', 11);
              };
        final container = _authControllerContainer(repository);
        addTearDown(repository.dispose);
        addTearDown(container.dispose);

        await pumpAuthScreen(tester, container: container);

        await tester.enterText(
          find.descendant(
            of: find.byKey(AuthFormKeys.phoneField),
            matching: find.byType(EditableText),
          ),
          '9999999999',
        );
        await tester.pump();
        await tester.tap(find.byKey(AuthFormKeys.sendCode));
        await tester.pump();

        expect(repository.verifyPhoneNumberCallCount, 1);
        expect(
          tester
              .widget<TextField>(
                find.descendant(
                  of: find.byKey(AuthFormKeys.phoneField),
                  matching: find.byType(TextField),
                ),
              )
              .enabled,
          false,
        );
        expect(
          tester
              .widget<CatchFieldCountryCodePicker>(
                find.byType(CatchFieldCountryCodePicker),
              )
              .onChanged,
          isNull,
        );

        await tester.tap(find.byKey(AuthFormKeys.sendCode));
        await tester.tap(find.byType(CatchFieldCountryCodePicker));
        await tester.pump();

        expect(repository.verifyPhoneNumberCallCount, 1);
        expect(find.byType(CatchSearchSheet<String>), findsNothing);

        requestGate.complete();
        await pumpFeatureUi(tester);

        expect(container.read(authControllerProvider).step, AuthStep.otp);
      },
    );

    testWidgets('phone form shows validation before sending OTP', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);

      await pumpAuthScreen(tester, container: container);

      await tester.enterText(
        find.descendant(
          of: find.byKey(AuthFormKeys.phoneField),
          matching: find.byType(EditableText),
        ),
        '123',
      );
      await tester.pump();
      expect(find.text('Enter the full mobile number.'), findsNothing);
      // The keyboard's done key names the problem under the field.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Enter the full mobile number.'), findsOneWidget);

      // Send code waits for a plausible number.
      await tester.tap(find.byKey(AuthFormKeys.sendCode));
      await tester.pump();
      expect(repository.verifyPhoneNumberCallCount, 0);
      expect(container.read(authControllerProvider).step, AuthStep.phone);
    });

    testWidgets('OTP entry verifies with the stored verification id', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..onVerifyPhoneNumber =
            ({
              required verificationCompleted,
              required verificationFailed,
              required codeSent,
              required codeAutoRetrievalTimeout,
            }) {
              codeSent('verification-id', 11);
            };
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .sendOtp('9999999999', '+91');

      await pumpAuthScreen(tester, container: container);

      await tester.enterText(find.byKey(AuthFormKeys.otpField), '123456');
      await tester.pump();
      await tester.pump();

      expect(repository.otpVerificationId, 'verification-id');
      expect(repository.otpSmsCode, '123456');
    });

    testWidgets('OTP entry ignores duplicate submits while pending', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..signInWithOtpCompleter = Completer<void>()
        ..onVerifyPhoneNumber =
            ({
              required verificationCompleted,
              required verificationFailed,
              required codeSent,
              required codeAutoRetrievalTimeout,
            }) {
              codeSent('verification-id', 11);
            };
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .sendOtp('9999999999', '+91');

      await pumpAuthScreen(tester, container: container);

      await tester.enterText(find.byKey(AuthFormKeys.otpField), '123456');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(repository.signInWithOtpCallCount, 1);

      repository.signInWithOtpCompleter!.complete();
      await pumpFeatureUi(tester);
    });

    testWidgets('OTP verification errors settle back into an editable state', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..signInWithOtpError = FirebaseAuthException(
          code: 'invalid-verification-code',
        )
        ..onVerifyPhoneNumber =
            ({
              required verificationCompleted,
              required verificationFailed,
              required codeSent,
              required codeAutoRetrievalTimeout,
            }) {
              codeSent('verification-id', 11);
            };
      final container = _authControllerContainer(repository);
      addTearDown(repository.dispose);
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .sendOtp('9999999999', '+91');

      await pumpAuthScreen(tester, container: container);

      await tester.enterText(find.byKey(AuthFormKeys.otpField), '123456');
      await pumpFeatureUi(tester);

      expect(
        find.text('That code didn’t match. Check it and try again.'),
        findsOneWidget,
      );
      expect(container.read(AuthController.verifyOtpMutation).isPending, false);
      expect(tester.takeException(), isNull);
    });
  });
}

ProviderContainer _authControllerContainer(
  FakeAuthRepository repository, {
  String defaultCountryCode = '+91',
}) {
  return ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(repository),
      authInitialCountryDialCodeProvider.overrideWithValue(defaultCountryCode),
    ],
  );
}
