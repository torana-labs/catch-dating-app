import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/auth/auth_screen.dart';
import 'package:catch_pages/sign_in/auth_controller.dart';
import 'package:catch_pages/sign_in/auth_step_screen.dart';
import 'package:catch_pages/sign_in/phone_step.dart';
import 'package:catch_pages/sign_in/sign_in_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/phone/country_dial_code_picker.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';
import '../support/contract_preview.dart';
import '../support/page_preview.dart';
import '../support/widgetbook_harness.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Screen states',
  type: AuthScreen,
  path: '[P3 utility surfaces]/Auth',
)
Widget authScreenStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'AuthScreen',
    contractId: 'screen.auth.flow',
    children: [
      WidgetbookPageStateCard(
        label: 'phone entry',
        child: _authFrame(child: const AuthScreen()),
      ),
      WidgetbookPageStateCard(
        label: 'otp entry cooldown',
        child: _authFrame(
          mode: _AuthPreviewMode.otpEntry,
          child: const AuthScreen(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'send code pending',
        child: _authFrame(
          mode: _AuthPreviewMode.sendCodePending,
          child: const AuthScreen(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'send code error',
        child: _authFrame(
          mode: _AuthPreviewMode.sendCodeError,
          child: const AuthScreen(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'verify code pending',
        child: _authFrame(
          mode: _AuthPreviewMode.verifyCodePending,
          child: const AuthScreen(initialOtpCode: '137289'),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'verify code error',
        child: _authFrame(
          mode: _AuthPreviewMode.verifyCodeError,
          child: const AuthScreen(initialOtpCode: '137289'),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'resend pending',
        child: _authFrame(
          mode: _AuthPreviewMode.resendPending,
          child: const AuthScreen(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'resend error',
        child: _authFrame(
          mode: _AuthPreviewMode.resendError,
          child: const AuthScreen(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'phone entry text scale 2',
        child: _authFrame(
          textScaler: const TextScaler.linear(2),
          child: const AuthScreen(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'otp reduced motion',
        child: _authFrame(
          mode: _AuthPreviewMode.otpEntry,
          disableAnimations: true,
          child: const AuthScreen(),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Country code selector states',
  type: PhoneCountryCodePicker,
  path: '[P3 utility surfaces]/Auth',
)
Widget countryCodeSelectorStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'PhoneCountryCodePicker',
    contractId: 'component.auth.country_code_selector',
    children: [
      WidgetbookPageStateCard(
        label: 'India default',
        child: Align(
          alignment: Alignment.centerLeft,
          child: PhoneCountryCodePicker(
            countryCode: '+91',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'US default',
        child: Align(
          alignment: Alignment.centerLeft,
          child: PhoneCountryCodePicker(
            countryCode: '+1',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Adapter states',
  type: CountryDialCodePicker,
  path: '[P3 utility surfaces]/Auth',
)
Widget countryDialCodePickerStates(BuildContext context) {
  return const WidgetbookPageCatalogFrame(
    title: 'CountryDialCodePicker',
    contractId: 'catch.field.country_code_picker',
    children: [
      WidgetbookPageStateCard(
        label: 'embedded',
        description:
            'The platform adapter hands the field look to the country list; '
            'the field draws the chip.',
        child: Align(
          alignment: Alignment.centerLeft,
          child: CountryDialCodePicker(
            dialCode: '+91',
            countryIso: 'IN',
            searchHint: 'Search countries',
            embedded: true,
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'standalone',
        description:
            'Standing alone, the field draws the closed state on its '
            "surface: the flag, the dial code and Catch's chevron. The "
            'adapted country picker draws only the open list.',
        child: Align(
          alignment: Alignment.centerLeft,
          child: CountryDialCodePicker(
            dialCode: '+61',
            countryIso: 'AU',
            searchHint: 'Search countries',
            onChanged: widgetbookIgnoreString,
          ),
        ),
      ),
    ],
  );
}

const _signInPath = '[P3 utility surfaces]/Auth/Sign in';

Widget _signInPhone(Widget body, {double textScale = 1}) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: CatchRoot(child: CatchScreen(bodyScrolls: false, body: body)),
    ),
  ),
);

SignInBody _signInBody({
  AppRole role = AppRole.consumer,
  String phone = '',
  bool canSend = false,
  bool sending = false,
  String? phoneError,
  String? sendError,
  bool codeSent = false,
  String code = '',
  int secondsUntilResend = 0,
  bool resending = false,
  bool verifying = false,
  String? verifyError,
  String? resendError,
}) => SignInBody(
  role: role,
  onHeaderAction: widgetbookNoop,
  countryCode: '+91',
  phoneController: TextEditingController(text: phone),
  canSend: canSend,
  sending: sending,
  phoneError: phoneError,
  sendError: sendError,
  onCountryChanged: (_) {},
  onPhoneChanged: (_) {},
  onSend: widgetbookNoop,
  onPhoneSubmitted: widgetbookNoop,
  termsUri: Uri.parse('https://example.com/terms'),
  privacyUri: Uri.parse('https://example.com/privacy'),
  onOpenLink: (_) {},
  codeSent: codeSent,
  displayPhoneNumber: '+91 98765 43210',
  codeController: TextEditingController(text: code),
  secondsUntilResend: secondsUntilResend,
  canResend: codeSent && secondsUntilResend == 0 && !resending,
  resending: resending,
  verifying: verifying,
  verifyError: verifyError,
  resendError: resendError,
  onCodeChanged: (_) {},
  onCodeSubmitted: (_) {},
  onResend: widgetbookNoop,
  onChangeNumber: verifying ? null : widgetbookNoop,
);

@widgetbook.UseCase(
  name: 'The number, before a code is sent',
  type: SignInBody,
  path: _signInPath,
)
Widget signInPhoneStates(BuildContext context) => WidgetbookScrollCatalogFrame(
  title: 'SignInBody',
  catalogId: 'auth.sign_in_phone',
  children: [
    WidgetbookPageStateCard(
      label: 'Guest app, empty',
      child: _signInPhone(_signInBody()),
    ),
    WidgetbookPageStateCard(
      label: 'Host app, empty',
      child: _signInPhone(_signInBody(role: AppRole.host)),
    ),
    WidgetbookPageStateCard(
      label: 'A number that can be sent',
      child: _signInPhone(_signInBody(phone: '9876543210', canSend: true)),
    ),
    WidgetbookPageStateCard(
      label: 'Not a number yet',
      child: _signInPhone(
        _signInBody(
          phone: '98765',
          phoneError: 'That number doesn’t look right.',
        ),
      ),
    ),
    WidgetbookPageStateCard(
      label: 'Sending',
      child: _signInPhone(_signInBody(phone: '9876543210', sending: true)),
    ),
    WidgetbookPageStateCard(
      label: 'The send failed',
      child: _signInPhone(
        _signInBody(
          phone: '9876543210',
          canSend: true,
          sendError: 'Too many tries. Wait a minute and try again.',
        ),
      ),
    ),
    WidgetbookPageStateCard(
      label: 'Host app at 2× text',
      child: _signInPhone(
        _signInBody(role: AppRole.host, phone: '9876543210', canSend: true),
        textScale: 2,
      ),
    ),
  ],
);

@widgetbook.UseCase(
  name: 'The code, once it is on its way',
  type: SignInBody,
  path: _signInPath,
)
Widget signInCodeStates(BuildContext context) => WidgetbookScrollCatalogFrame(
  title: 'SignInBody',
  catalogId: 'auth.sign_in_code',
  children: [
    WidgetbookPageStateCard(
      label: 'Counting down',
      child: _signInPhone(_signInBody(codeSent: true, secondsUntilResend: 42)),
    ),
    WidgetbookPageStateCard(
      label: 'Send again ready',
      child: _signInPhone(_signInBody(codeSent: true, code: '137')),
    ),
    WidgetbookPageStateCard(
      label: 'Signing in',
      child: _signInPhone(
        _signInBody(codeSent: true, code: '137289', verifying: true),
      ),
    ),
    WidgetbookPageStateCard(
      label: 'The code was refused',
      child: _signInPhone(
        _signInBody(
          codeSent: true,
          code: '137289',
          verifyError: 'That code is invalid. Please try again.',
        ),
      ),
    ),
    WidgetbookPageStateCard(
      label: 'A new code could not be sent',
      child: _signInPhone(
        _signInBody(
          codeSent: true,
          resendError: 'Too many tries. Wait a minute and try again.',
        ),
      ),
    ),
    WidgetbookPageStateCard(
      label: 'Host app counting down at 2× text',
      child: _signInPhone(
        _signInBody(role: AppRole.host, codeSent: true, secondsUntilResend: 42),
        textScale: 2,
      ),
    ),
  ],
);

Widget _authFrame({
  required Widget child,
  _AuthPreviewMode mode = _AuthPreviewMode.phoneEntry,
  TextScaler? textScaler,
  bool disableAnimations = false,
}) {
  return WidgetbookUtilityDeviceFrame(
    child: _AuthScope(
      mode: mode,
      textScaler: textScaler,
      disableAnimations: disableAnimations,
      child: child,
    ),
  );
}

enum _AuthPreviewMode {
  phoneEntry,
  otpEntry,
  sendCodePending,
  sendCodeError,
  verifyCodePending,
  verifyCodeError,
  resendPending,
  resendError,
}

class _AuthScope extends StatelessWidget {
  const _AuthScope({
    required this.child,
    this.mode = _AuthPreviewMode.phoneEntry,
    this.textScaler,
    this.disableAnimations = false,
  });

  final Widget child;
  final _AuthPreviewMode mode;
  final TextScaler? textScaler;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    Widget scoped = WidgetbookFixtureScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          const _WidgetbookAuthRepository(),
        ),
        authInitialCountryDialCodeProvider.overrideWithValue('+91'),
      ],
      child: _AuthPreviewSeeder(mode: mode, child: child),
    );

    if (textScaler != null || disableAnimations) {
      scoped = WidgetbookMediaOverride(
        textScaler: textScaler,
        disableAnimations: disableAnimations,
        child: scoped,
      );
    }

    return scoped;
  }
}

class _AuthPreviewSeeder extends ConsumerStatefulWidget {
  const _AuthPreviewSeeder({required this.mode, required this.child});

  final _AuthPreviewMode mode;
  final Widget child;

  @override
  ConsumerState<_AuthPreviewSeeder> createState() => _AuthPreviewSeederState();
}

class _AuthPreviewSeederState extends ConsumerState<_AuthPreviewSeeder> {
  static const _phoneNumber = '9876543210';
  static const _countryCode = '+91';

  Completer<void>? _pendingCompleter;
  var _seeded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_seed()));
  }

  @override
  void didUpdateWidget(covariant _AuthPreviewSeeder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) {
      _seeded = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_seed()));
    }
  }

  @override
  void dispose() {
    final completer = _pendingCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    super.dispose();
  }

  Future<void> _seed() async {
    if (!mounted || _seeded) return;
    _seeded = true;
    AuthController.sendOtpMutation.reset(ref);
    AuthController.verifyOtpMutation.reset(ref);

    switch (widget.mode) {
      case _AuthPreviewMode.phoneEntry:
        ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
        break;
      case _AuthPreviewMode.otpEntry:
        await _seedOtpStep();
        break;
      case _AuthPreviewMode.sendCodePending:
        ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
        _runPending(AuthController.sendOtpMutation);
        break;
      case _AuthPreviewMode.sendCodeError:
        ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
        _runError(
          AuthController.sendOtpMutation,
          const NetworkException(
            'widgetbook-send-code-failed',
            'We could not send the code. Check your connection and try again.',
            context: BackendErrorContext(
              service: BackendService.auth,
              action: 'send verification code',
              resource: 'phone_auth',
            ),
          ),
        );
        break;
      case _AuthPreviewMode.verifyCodePending:
        await _seedOtpStep();
        _runPending(AuthController.verifyOtpMutation);
        break;
      case _AuthPreviewMode.verifyCodeError:
        await _seedOtpStep();
        _runError(
          AuthController.verifyOtpMutation,
          const ValidationException(
            'That code is invalid. Please try again.',
            code: 'invalid-verification-code',
            context: BackendErrorContext(
              service: BackendService.auth,
              action: 'verify sms code',
              resource: 'phone_auth',
            ),
          ),
        );
        break;
      case _AuthPreviewMode.resendPending:
        await _seedOtpStep();
        _runPending(AuthController.sendOtpMutation);
        break;
      case _AuthPreviewMode.resendError:
        await _seedOtpStep();
        _runError(
          AuthController.sendOtpMutation,
          const NetworkException(
            'widgetbook-resend-code-failed',
            'We could not resend the code. Please try again.',
            context: BackendErrorContext(
              service: BackendService.auth,
              action: 'resend verification code',
              resource: 'phone_auth',
            ),
          ),
        );
        break;
    }
  }

  Future<void> _seedOtpStep() async {
    await ref
        .read(authControllerProvider.notifier)
        .sendOtp(_phoneNumber, _countryCode);
  }

  void _runPending(Mutation<void> mutation) {
    final completer = Completer<void>();
    _pendingCompleter = completer;
    unawaited(mutation.run(ref, (_) => completer.future));
  }

  void _runError(Mutation<void> mutation, Object error) {
    unawaited(mutation.run(ref, (_) async => throw error).catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _WidgetbookAuthRepository implements AuthRepository {
  const _WidgetbookAuthRepository();

  @override
  User? get currentUser => null;

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(null);

  @override
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    int? forceResendingToken,
    required void Function(String verificationId, int? resendToken) codeSent,
    required void Function(AppException e) verificationFailed,
    required void Function(PhoneAuthCredential credential)
    verificationCompleted,
  }) async {
    codeSent('widgetbook-verification-id', null);
  }

  @override
  Future<void> signInWithOtp({
    required String verificationId,
    required String smsCode,
  }) async {}

  @override
  Future<void> signInWithCredential(AuthCredential credential) async {}

  @override
  Future<void> signOut() async {}
}

@widgetbook.UseCase(
  name: 'Phone number states',
  type: AuthPhoneNumberField,
  path: '[P3 utility surfaces]/Auth',
)
Widget authPhoneNumberFieldStates(BuildContext context) {
  Widget field({bool hasError = false, bool enabled = true}) =>
      AuthPhoneNumberField(
        label: 'Your mobile number',
        placeholder: 'Mobile number',
        controller: TextEditingController(text: '98765 43210'),
        countryCode: '+91',
        enabled: enabled,
        hasError: hasError,
        onCountryChanged: (_) {},
      );

  return WidgetbookContractFrame(
    title: 'AuthPhoneNumberField',
    contractId: 'screen.auth.phone_number',
    states: const ['resting', 'error', 'disabled'],
    children: [
      WidgetbookContractStateCard(label: 'resting', child: field()),
      WidgetbookContractStateCard(label: 'error', child: field(hasError: true)),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: field(enabled: false),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Legal line',
  type: AuthLegalText,
  path: '[P3 utility surfaces]/Auth',
)
Widget authLegalLineStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'AuthLegalText',
    contractId: 'screen.auth.legal_line',
    states: const ['linked', 'unlinked'],
    children: [
      WidgetbookContractStateCard(
        label: 'linked',
        child: AuthLegalText(
          termsUri: Uri.parse('https://example.com/terms'),
          privacyUri: Uri.parse('https://example.com/privacy'),
          onOpen: (_) {},
        ),
      ),
      WidgetbookContractStateCard(
        label: 'unlinked',
        child: AuthLegalText(termsUri: null, privacyUri: null, onOpen: (_) {}),
      ),
    ],
  );
}
