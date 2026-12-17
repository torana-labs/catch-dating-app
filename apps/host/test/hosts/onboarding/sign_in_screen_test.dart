import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/pages/sign_in/auth_controller.dart';
import 'package:catch_dating_app/pages/startup/splash_screen.dart';
import 'package:catch_host_app/onboarding/sign_in_body.dart';
import 'package:catch_host_app/onboarding/sign_in_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The sign-in route under the conditions the guest sign-in's retired Host
// branch was held to: the brand where startup left it, large text, a short
// screen under the keyboard, and reduced motion.
void main() {
  setUp(() => AppConfig.configureEntrypointRole(AppRole.host));
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  for (final size in [const Size(390, 844), const Size(1024, 1366)]) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'the wordmark stays where startup left it at $size in ${theme.name}',
        (tester) async {
          _surface(tester, size);
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: theme,
              home: const SplashScreen(),
            ),
          );
          await tester.pump();
          final startup = tester.getRect(
            find.byKey(StartupBrandHeader.markKey),
          );

          final container = _container(_codeSender('anchor'));
          addTearDown(container.dispose);
          await _pumpSignIn(tester, container, theme: theme);
          expect(
            tester.getRect(find.byKey(StartupBrandHeader.markKey)),
            startup,
          );

          await _sendCode(tester);
          expect(container.read(authControllerProvider).step, AuthStep.otp);
          expect(find.byKey(HostSignInBody.codeKey), findsOneWidget);
          expect(
            tester.getRect(find.byKey(StartupBrandHeader.markKey)),
            startup,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('large text keeps sign-in usable in ${theme.name}', (
      tester,
    ) async {
      _surface(tester, const Size(320, 700));
      final container = _container(_codeSender('large-text'));
      addTearDown(container.dispose);
      await _pumpSignIn(
        tester,
        container,
        theme: theme,
        textScale: 2,
        keyboardInset: 260,
      );
      expect(tester.takeException(), isNull);

      await _sendCode(tester);
      expect(container.read(authControllerProvider).step, AuthStep.otp);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byKey(HostSignInBody.changeKey));
      await tester.tap(find.byKey(HostSignInBody.changeKey));
      await pumpFeatureUi(tester);
      expect(container.read(authControllerProvider).step, AuthStep.phone);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'a short screen keeps each control above the keyboard in ${theme.name}',
      (tester) async {
        const visibleBottom = 480.0 - 220.0;
        _surface(tester, const Size(320, 480));
        final container = _container(_codeSender('short-screen'));
        addTearDown(container.dispose);
        await _pumpSignIn(
          tester,
          container,
          theme: theme,
          textScale: 2,
          keyboardInset: 220,
          disableAnimations: true,
        );

        Future<void> expectAboveKeyboard(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pump();
          final rect = tester.getRect(finder);
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(visibleBottom));
        }

        final phone = find.byKey(HostSignInBody.phoneKey);
        await expectAboveKeyboard(phone);
        await tester.enterText(phone, '9999999999');
        await tester.pump();
        await expectAboveKeyboard(find.byKey(HostSignInBody.sendKey));
        await tester.tap(find.byKey(HostSignInBody.sendKey));
        await pumpFeatureUi(tester);
        expect(container.read(authControllerProvider).step, AuthStep.otp);

        await expectAboveKeyboard(find.byType(CatchCodeInput));
        await expectAboveKeyboard(find.byKey(HostSignInBody.changeKey));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('reduced motion shows the settled screen on the first frame', (
    tester,
  ) async {
    _surface(tester, const Size(390, 844));
    final container = _container(FakeAuthRepository());
    addTearDown(container.dispose);
    await _pumpSignIn(tester, container, disableAnimations: true);

    expect(tester.hasRunningAnimations, isFalse);
    final send = find.byKey(HostSignInBody.sendKey);
    final opacity = tester.widgetList<FadeTransition>(
      find.ancestor(of: send, matching: find.byType(FadeTransition)),
    );
    for (final fade in opacity) {
      expect(fade.opacity.value, 1);
    }
  });
}

void _surface(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

FakeAuthRepository _codeSender(String verificationId) => FakeAuthRepository()
  ..onVerifyPhoneNumber =
      ({
        required verificationCompleted,
        required verificationFailed,
        required codeSent,
        required codeAutoRetrievalTimeout,
      }) => codeSent(verificationId, 11);

ProviderContainer _container(FakeAuthRepository repository) {
  addTearDown(repository.dispose);
  return ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(repository),
      authInitialCountryDialCodeProvider.overrideWithValue('+91'),
    ],
  );
}

Future<void> _pumpSignIn(
  WidgetTester tester,
  ProviderContainer container, {
  ThemeMode theme = ThemeMode.light,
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
        themeMode: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardInset),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: const HostSignInScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(HostSignInBody.entranceDuration);
}

Future<void> _sendCode(WidgetTester tester) async {
  final phone = find.byKey(HostSignInBody.phoneKey);
  await tester.ensureVisible(phone);
  await tester.enterText(phone, '9999999999');
  await tester.pump();
  await tester.ensureVisible(find.byKey(HostSignInBody.sendKey));
  await tester.tap(find.byKey(HostSignInBody.sendKey));
  await pumpFeatureUi(tester);
}
