import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_pages/sign_in/sign_in_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    AppRole role = AppRole.consumer,
    Size size = const Size(393, 852),
    ThemeMode theme = ThemeMode.light,
    double textScale = 1,
    bool canSend = true,
    bool sending = false,
    String? sendError,
    String? phoneError,
    bool codeSent = false,
    int seconds = 24,
    bool resending = false,
    bool verifying = false,
    String? verifyError,
  }) async {
    final calls = <String>[];
    final phone = TextEditingController(text: '9000000015');
    final code = TextEditingController(text: '4819');
    addTearDown(phone.dispose);
    addTearDown(code.dispose);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: CatchRoot(
          // As the sign-in screen frames it: the frame scrolls the body.
          child: CatchScreen(
            fill: true,
            body: SignInBody(
              role: role,
              onHeaderAction: () => calls.add('header'),
              countryCode: '+91',
              phoneController: phone,
              canSend: canSend,
              sending: sending,
              sendError: sendError,
              phoneError: phoneError,
              onCountryChanged: (value) => calls.add('country:$value'),
              onPhoneChanged: (value) => calls.add('phone:$value'),
              onSend: () => calls.add('send'),
              onPhoneSubmitted: () => calls.add('submitted'),
              termsUri: Uri.parse('https://example.com/terms'),
              privacyUri: Uri.parse('https://example.com/privacy'),
              onOpenLink: (uri) => calls.add('open:$uri'),
              codeSent: codeSent,
              displayPhoneNumber: '+91 90000 00015',
              codeController: code,
              secondsUntilResend: seconds,
              canResend: seconds == 0 && !resending,
              resending: resending,
              verifying: verifying,
              verifyError: verifyError,
              onCodeChanged: (value) => calls.add('code:$value'),
              onCodeSubmitted: (value) => calls.add('code-submitted:$value'),
              onResend: () => calls.add('resend'),
              onChangeNumber: () => calls.add('change'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return calls;
  }

  group('the number', () {
    testWidgets('the guest app heads it with the wordmark and Look around '
        'first', (tester) async {
      final calls = await pump(tester);

      expect(find.byType(CatchWordmark), findsOneWidget);
      expect(find.bySemanticsLabel(Brand.name), findsOneWidget);
      expect(find.byType(CatchTopBar), findsNothing);
      expect(find.text('Your mobile number'), findsOneWidget);
      expect(
        find.text(
          'We’ll text you a code. New here? The same code creates your '
          'account.',
        ),
        findsOneWidget,
      );
      expect(find.text('+91'), findsOneWidget);

      await tester.tap(find.text('Look around first'));
      await tester.tap(find.byKey(AuthFormKeys.sendCode));
      await tester.enterText(find.byKey(AuthFormKeys.phoneField), '90000');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(calls, ['header', 'send', 'phone:90000', 'submitted']);
    });

    testWidgets('the Host app heads it with host and the guest app link', (
      tester,
    ) async {
      final calls = await pump(tester, role: AppRole.host);

      expect(find.bySemanticsLabel(Brand.storesHostAppName), findsOneWidget);
      expect(find.text('Look around first'), findsNothing);
      expect(find.text('Your mobile number'), findsOneWidget);

      await tester.tap(find.text('Get the guest app'));
      expect(calls, ['header']);
    });

    testWidgets('a number that cannot be sent keeps Send code off', (
      tester,
    ) async {
      final calls = await pump(
        tester,
        canSend: false,
        phoneError: 'That number doesn’t look right.',
      );

      expect(find.text('That number doesn’t look right.'), findsOneWidget);
      await tester.tap(find.byKey(AuthFormKeys.sendCode));
      expect(calls, isEmpty);
    });

    testWidgets('a failed request shows why', (tester) async {
      await pump(tester, sendError: 'Too many attempts. Try again later.');

      expect(find.text('Too many attempts. Try again later.'), findsOneWidget);
    });

    testWidgets('the terms line sits over Send code, low on the screen', (
      tester,
    ) async {
      await pump(tester);

      final legal = tester.getRect(find.byKey(AuthFormKeys.legal));
      final send = tester.getRect(find.byKey(AuthFormKeys.sendCode));
      final helper = tester.getRect(
        find.textContaining('We’ll text you a code'),
      );
      expect(
        find.textContaining('By continuing you agree to', findRichText: true),
        findsOneWidget,
      );
      expect(legal.bottom, lessThanOrEqualTo(send.top));
      expect(legal.top, greaterThan(helper.bottom + CatchSpacing.s12));
      expect(send.bottom, greaterThan(852 / 2));
    });
  });

  group('the code', () {
    testWidgets('settles the number with Change and counts down', (
      tester,
    ) async {
      final calls = await pump(tester, codeSent: true);

      expect(find.text('+91 90000 00015'), findsOneWidget);
      expect(find.byType(CatchCodeInput), findsOneWidget);
      expect(find.text('Sent by text. Send again in 0:24'), findsOneWidget);
      expect(find.text('Send again'), findsNothing);
      expect(find.byKey(AuthFormKeys.sendCode), findsNothing);
      expect(find.byKey(AuthFormKeys.legal), findsNothing);
      expect(find.byKey(AuthFormKeys.phoneField), findsNothing);

      await tester.tap(find.byKey(AuthFormKeys.changeNumber));
      expect(calls, ['change']);
    });

    testWidgets('offers Send again at zero', (tester) async {
      final calls = await pump(tester, codeSent: true, seconds: 0);

      await tester.tap(find.text('Send again'));
      expect(calls, ['resend']);
    });

    testWidgets('says it is signing in, or why the code was refused', (
      tester,
    ) async {
      await pump(tester, codeSent: true, verifying: true);
      expect(find.text('Signing in…'), findsOneWidget);

      await pump(
        tester,
        codeSent: true,
        verifyError: 'That code is not right.',
      );
      expect(find.byKey(AuthFormKeys.otpError), findsOneWidget);
    });

    testWidgets('keeps the number on one line at large text', (tester) async {
      await pump(
        tester,
        codeSent: true,
        textScale: 2,
        size: const Size(320, 700),
      );

      final number = find.text('+91 90000 00015');
      expect(tester.widget<Text>(number).maxLines, 1);
      expect(
        tester.getRect(find.byKey(AuthFormKeys.changeNumber)).top,
        greaterThanOrEqualTo(tester.getRect(number).bottom),
      );
      expect(tester.takeException(), isNull);
    });
  });

  for (final width in [393.0, 720.0, 1180.0]) {
    for (final role in AppRole.values) {
      for (final theme in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('the ${role.name} header shares one line and one content '
            'edge at $width in ${theme.name}', (tester) async {
          await pump(tester, role: role, theme: theme, size: Size(width, 900));

          final wordmark = tester.getRect(find.byType(CatchWordmark));
          final action = tester.getRect(find.byKey(AuthFormKeys.headerAction));
          final field = tester.getRect(find.byType(PhoneNumberField));
          final send = tester.getRect(find.byKey(AuthFormKeys.sendCode));
          expect(action.center.dy, closeTo(wordmark.center.dy, 0.5));
          expect(action.right, closeTo(send.right, 0.5));
          expect(wordmark.left, closeTo(send.left, 0.5));
          expect(field.width, closeTo(send.width, 0.5));
          expect(send.width, lessThanOrEqualTo(CatchLayout.maxContentWidth));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
