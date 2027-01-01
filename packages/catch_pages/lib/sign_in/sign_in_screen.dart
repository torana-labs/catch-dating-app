import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/auth_controller.dart';
import 'package:catch_pages/sign_in/auth_input.dart';
import 'package:catch_pages/sign_in/auth_presentation_state.dart';
import 'package:catch_pages/sign_in/sign_in_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Sign-in for both apps: the phone number and its code on one screen.
///
/// It keeps the auth flow's controller and its mutations: Send code runs
/// `AuthController.sendOtp`, the sixth digit runs `verifyOtp`, Send again
/// reruns `sendOtp` once the cooldown ends, and Change goes back to the
/// number. Signing in moves the router on. The screen owns the typed number,
/// the digits and the countdown, which are UI mechanics, and the header's way
/// out: the guest app leaves for the screen before it, or Explore; the Host
/// app opens the guest app's download page.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({
    super.key,
    required this.role,
    this.initialPhoneNumber = '',
    this.initialOtpCode = '',
    this.initialResendSeconds,
    this.animateEntrance = true,
  });

  final AppRole role;
  final String initialPhoneNumber;

  /// Seeds the code step, for previews and tests.
  final String initialOtpCode;
  final int? initialResendSeconds;

  /// Off in captures, which want the settled screen.
  final bool animateEntrance;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: SignInBody.entranceDuration,
  );
  var _entranceStarted = false;
  late final TextEditingController _phone;
  late final TextEditingController _code;
  var _showPhoneError = false;
  Timer? _tick;
  var _secondsUntilResend = 0;
  late int? _seededResendSeconds = widget.initialResendSeconds;

  @override
  void initState() {
    super.initState();
    final data = ref.read(authControllerProvider);
    _phone = TextEditingController(
      text: data.phoneNumber.isEmpty
          ? widget.initialPhoneNumber
          : data.phoneNumber,
    );
    _code = TextEditingController(text: widget.initialOtpCode);
    if (data.step == AuthStep.otp) {
      _restartCountdown(_seededResendSeconds);
      _seededResendSeconds = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    if (!widget.animateEntrance || MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _tick?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _restartCountdown([int? seconds]) {
    _tick?.cancel();
    _secondsUntilResend =
        seconds ?? AuthOtpEntryViewState.resendCooldown.inSeconds;
    if (_secondsUntilResend <= 0) return;
    _tick = ref.read(appClockProvider).periodic(
      CatchMotion.authOtpCooldownTick,
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _secondsUntilResend--);
        if (_secondsUntilResend <= 0) timer.cancel();
      },
    );
  }

  void _send() {
    if (ref.read(AuthController.sendOtpMutation).isPending) return;
    if (AuthInput.phoneNumberIssue(_phone.text) != null) {
      // Send code waits for a plausible number; the keyboard's done key
      // names the problem once, under the field.
      setState(() => _showPhoneError = true);
      return;
    }
    final countryCode = ref.read(authControllerProvider).countryCode;
    unawaited(
      AuthController.sendOtpMutation
          .run(ref, (tx) async {
            await tx
                .get(authControllerProvider.notifier)
                .sendOtp(_phone.text.trim(), countryCode);
          })
          .catchError((Object _) {}),
    );
  }

  void _phoneChanged(String _) {
    ref.read(authControllerProvider.notifier).clearSendOtpErrorIfIdle();
    setState(() => _showPhoneError = false);
  }

  void _verify(String code) {
    if (!AuthInput.isCompleteOtpCode(code)) return;
    if (ref.read(AuthController.verifyOtpMutation).isPending) return;
    unawaited(
      AuthController.verifyOtpMutation
          .run(ref, (tx) async {
            await tx.get(authControllerProvider.notifier).verifyOtp(code);
          })
          .catchError((Object _) {
            // Corrected while the wrong one was checked.
            if (mounted && _code.text != code) _verify(_code.text);
          }),
    );
  }

  void _codeChanged(String value) {
    if (!ref.read(AuthController.verifyOtpMutation).isPending) {
      AuthController.verifyOtpMutation.reset(ref);
    }
    setState(() {});
    if (AuthInput.isCompleteOtpCode(value)) _verify(value);
  }

  void _resend() {
    final data = ref.read(authControllerProvider);
    if (_secondsUntilResend > 0 || data.phoneNumber.isEmpty) return;
    _code.clear();
    AuthController.verifyOtpMutation.reset(ref);
    AuthController.sendOtpMutation.reset(ref);
    setState(_restartCountdown);
    unawaited(
      AuthController.sendOtpMutation
          .run(ref, (tx) async {
            await tx
                .get(authControllerProvider.notifier)
                .sendOtp(data.phoneNumber, data.countryCode);
          })
          .catchError((Object _) {}),
    );
  }

  void _changeNumber() {
    _tick?.cancel();
    _code.clear();
    AuthController.verifyOtpMutation.reset(ref);
    ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone);
  }

  void _headerAction() {
    switch (widget.role) {
      case AppRole.consumer:
        _lookAround();
      case AppRole.host:
        unawaited(_openGuestApp());
    }
  }

  /// Leaves sign-in for the screen before it, or Explore when sign-in was
  /// opened directly.
  void _lookAround() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    GoRouter.maybeOf(context)?.go(Routes.exploreScreen.path);
  }

  Future<bool> _openGuestApp() async {
    final brand = await ref.read(liveBrandProvider.future);
    if (!mounted) return false;
    return ref.read(externalLinkControllerProvider).openCatchApp(brand: brand);
  }

  void _openLink(Uri uri) =>
      unawaited(ref.read(externalLinkControllerProvider).openExternal(uri));

  String? _message(Object error) =>
      appErrorMessage(error, l10n: context.l10n, context: AppErrorContext.auth);

  @override
  Widget build(BuildContext context) {
    ref.listen(authControllerProvider.select((s) => s.step), (previous, next) {
      if (next == AuthStep.otp && previous != AuthStep.otp) {
        _code.clear();
        // A seeded countdown (previews and captures) applies to the first
        // code only; every later code starts the full cooldown.
        final seeded = _seededResendSeconds;
        _seededResendSeconds = null;
        setState(() => _restartCountdown(seeded));
      }
    });
    final data = ref.watch(authControllerProvider);
    final send = ref.watch(AuthController.sendOtpMutation);
    final verify = ref.watch(AuthController.verifyOtpMutation);
    final phoneView = AuthPhoneEntryViewState.from(
      data: data,
      isSendPending: send.isPending,
    );
    final codeView = AuthOtpEntryViewState.from(
      data: data,
      otpCode: _code.text,
      secondsUntilResend: _secondsUntilResend,
      isVerifyPending: verify.isPending,
      isSendPending: send.isPending,
    );
    final codeSent = data.step == AuthStep.otp;
    final sendError = send.hasError
        ? _message((send as MutationError).error)
        : null;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('sign-in'),
        // The send button stands at the foot of the page until the keyboard
        // or a large text size pushes it below, and then the frame scrolls.
        fill: true,
        body: SignInBody(
          role: widget.role,
          onHeaderAction: _headerAction,
          entrance: _entrance,
          countryCode: phoneView.countryCode,
          phoneController: _phone,
          canSend:
              phoneView.requestControlsEnabled &&
              AuthInput.phoneNumberIssue(_phone.text) == null,
          sending: phoneView.sendButtonLoading,
          phoneError: _showPhoneError
              ? context.l10n.authInvalidPhoneNumber
              : null,
          sendError: codeSent ? null : sendError,
          onCountryChanged: (code) =>
              ref.read(authControllerProvider.notifier).setCountryCode(code),
          onPhoneChanged: _phoneChanged,
          onSend: _send,
          onPhoneSubmitted: _send,
          termsUri: AppConfig.termsUrl,
          privacyUri: AppConfig.privacyPolicyUrl,
          onOpenLink: _openLink,
          codeSent: codeSent,
          displayPhoneNumber: codeView.displayPhoneNumber,
          codeController: _code,
          secondsUntilResend: codeView.secondsUntilResend,
          canResend: codeView.canResend,
          resending: codeView.isSendPending,
          verifying: verify.isPending,
          verifyError: verify.hasError
              ? _message((verify as MutationError).error)
              : null,
          resendError: codeSent ? sendError : null,
          onCodeChanged: _codeChanged,
          onCodeSubmitted: _verify,
          onResend: _resend,
          onChangeNumber: codeView.canChangeNumber ? _changeNumber : null,
        ),
      ),
    );
  }
}
