import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/onboarding/sign_in_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_pages/sign_in/auth_controller.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_pages/sign_in/sign_in_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/onboarding_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

// The Host sign-in route at phone, tablet and desktop widths, large text, a
// short screen under the keyboard, and reduced motion.
void main() {
  setUp(() => AppConfig.configureEntrypointRole(AppRole.host));
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  for (final size in [
    const Size(393, 852),
    const Size(720, 1024),
    const Size(1180, 820),
  ]) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'the wordmark heads the number and its code at $size in ${theme.name}',
        (tester) async {
          _surface(tester, size);
          final container = _container(_codeSender('anchor'));
          addTearDown(container.dispose);
          await _pumpSignIn(tester, container, theme: theme);
          expect(
            find.bySemanticsLabel(Brand.storesHostAppName),
            findsOneWidget,
          );
          expect(find.text('Get the guest app'), findsOneWidget);
          final wordmark = tester.getRect(find.byType(CatchWordmark));
          // A new host reads what the app does, between the wordmark and
          // the number.
          final pitch = tester.getRect(find.byKey(AuthFormKeys.hostPitch));
          expect(pitch.top, greaterThanOrEqualTo(wordmark.bottom));
          expect(
            pitch.bottom,
            lessThan(tester.getTopLeft(find.byKey(AuthFormKeys.phoneField)).dy),
          );

          await _sendCode(tester);
          expect(container.read(authControllerProvider).step, AuthStep.otp);
          // It stays through the code step, so nothing above the code moves.
          expect(tester.getRect(find.byKey(AuthFormKeys.hostPitch)), pitch);
          expect(find.byKey(AuthFormKeys.otpField), findsOneWidget);
          expect(find.byKey(AuthFormKeys.sendCode), findsNothing);
          expect(tester.getRect(find.byType(CatchWordmark)), wordmark);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('Get the guest app opens its download page', (tester) async {
    _surface(tester, const Size(393, 852));
    final opened = <Uri>[];
    final repository = FakeAuthRepository();
    addTearDown(repository.dispose);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        authInitialCountryDialCodeProvider.overrideWithValue('+91'),
        liveBrandProvider.overrideWith((ref) async => LiveBrand.generated),
        externalUrlLauncherProvider.overrideWithValue((
          uri, {
          mode = LaunchMode.platformDefault,
        }) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    addTearDown(container.dispose);
    await _pumpSignIn(tester, container);

    await tester.tap(find.byKey(AuthFormKeys.headerAction));
    await pumpFeatureUi(tester);
    expect(opened, hasLength(1));
  });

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

      await tester.ensureVisible(find.byKey(AuthFormKeys.changeNumber));

      await tester.pump();
      await tester.tap(find.byKey(AuthFormKeys.changeNumber));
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

        final phone = find.descendant(
          of: find.byKey(AuthFormKeys.phoneField),
          matching: find.byType(TextField),
        );
        await expectAboveKeyboard(phone);
        await tester.enterText(phone, '9999999999');
        await tester.pump();
        await expectAboveKeyboard(find.byKey(AuthFormKeys.sendCode));
        await tester.tap(find.byKey(AuthFormKeys.sendCode));
        await pumpFeatureUi(tester);
        expect(container.read(authControllerProvider).step, AuthStep.otp);

        await expectAboveKeyboard(find.byType(CatchCodeInput));
        await expectAboveKeyboard(find.byKey(AuthFormKeys.changeNumber));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('a code corrected while the wrong one is checked is tried '
      'next', (tester) async {
    _surface(tester, const Size(393, 852));
    final answer = Completer<void>();
    final repository = _codeSender('corrected')
      ..signInWithOtpCompleter = answer;
    final container = _container(repository);
    addTearDown(container.dispose);
    await _pumpSignIn(tester, container);
    await _sendCode(tester);
    final code = find.descendant(
      of: find.byKey(AuthFormKeys.otpField),
      matching: find.byType(EditableText),
    );

    await tester.enterText(code, '123456');
    await tester.pump();
    await tester.enterText(code, '654321');
    await tester.pump();
    expect(repository.signInWithOtpCallCount, 1);

    repository.signInWithOtpCompleter = null;
    answer.completeError(StateError('wrong code'));
    await pumpFeatureUi(tester);
    expect(repository.signInWithOtpCallCount, 2);
    expect(repository.otpSmsCode, '654321');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion shows the settled screen on the first frame', (
    tester,
  ) async {
    _surface(tester, const Size(390, 844));
    final container = _container(FakeAuthRepository());
    addTearDown(container.dispose);
    await _pumpSignIn(tester, container, disableAnimations: true);

    expect(tester.hasRunningAnimations, isFalse);
    final send = find.byKey(AuthFormKeys.sendCode);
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
  await tester.pump(SignInBody.entranceDuration);
}

Future<void> _sendCode(WidgetTester tester) async {
  final phone = find.byKey(AuthFormKeys.phoneField);
  await tester.ensureVisible(phone);
  await tester.enterText(phone, '9999999999');
  await tester.pump();
  await tester.ensureVisible(find.byKey(AuthFormKeys.sendCode));
  await tester.pump();
  await tester.tap(find.byKey(AuthFormKeys.sendCode));
  await pumpFeatureUi(tester);
}
