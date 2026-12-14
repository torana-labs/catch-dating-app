import 'dart:async';

import 'package:catch_dating_app/hosts/onboarding/sign_in_body.dart';
import 'package:catch_dating_app/pages/sign_in/auth_controller.dart';
import 'package:catch_dating_app/pages/sign_in/auth_input.dart';
import 'package:catch_dating_app/pages/sign_in/auth_presentation_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/brand/live_brand.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The host app's sign-in route: the phone number and its code on one screen.
///
/// It keeps the auth flow's controller and its mutations: Text me a code runs
/// `AuthController.sendOtp`, the sixth digit runs `verifyOtp`, Send again
/// reruns `sendOtp` once the cooldown ends, and Change goes back to the number.
/// Signing in moves the router on, as before. The screen owns the typed
/// number, the digits and the countdown, which are UI mechanics.
class HostSignInScreen extends ConsumerStatefulWidget {
  const HostSignInScreen({
    super.key,
    this.initialPhoneNumber = '',
    this.initialOtpCode = '',
    this.initialResendSeconds,
    this.animateEntrance = true,
  });

  final String initialPhoneNumber;

  /// Seeds the code step, for previews and tests.
  final String initialOtpCode;
  final int? initialResendSeconds;

  /// Off in captures, which want the settled screen.
  final bool animateEntrance;

  @override
  ConsumerState<HostSignInScreen> createState() => _HostSignInScreenState();
}

class _HostSignInScreenState extends ConsumerState<HostSignInScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: HostSignInBody.entranceDuration,
  );
  var _entranceStarted = false;
  late final TextEditingController _phone;
  late final TextEditingController _code;
  var _touched = false;
  Timer? _tick;
  var _secondsUntilResend = 0;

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
      _restartCountdown(widget.initialResendSeconds);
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
    if (AuthInput.phoneNumberIssue(_phone.text) != null) return;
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

  void _verify(String code) {
    if (!AuthInput.isCompleteOtpCode(code)) return;
    if (ref.read(AuthController.verifyOtpMutation).isPending) return;
    unawaited(
      AuthController.verifyOtpMutation
          .run(ref, (tx) async {
            await tx.get(authControllerProvider.notifier).verifyOtp(code);
          })
          .catchError((Object _) {}),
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

  void _getCatch() => unawaited(_openCatchApp());

  Future<bool> _openCatchApp() async {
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
        setState(_restartCountdown);
      }
    });
    final l10n = context.l10n;
    final t = CatchTokens.of(context);
    final data = ref.watch(authControllerProvider);
    final send = ref.watch(AuthController.sendOtpMutation);
    final verify = ref.watch(AuthController.verifyOtpMutation);
    final phoneValid = AuthInput.phoneNumberIssue(_phone.text) == null;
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
      child: CatchScaffold.standalone(
        key: const ValueKey<String>('host-sign-in'),
        backgroundColor: t.ground,
        resizeToAvoidBottomInset: true,
        body: HostSignInBody(
          entrance: _entrance,
          countryCode: data.countryCode,
          phoneController: _phone,
          canSend: phoneValid && !send.isPending,
          sending: send.isPending,
          phoneError: _touched && !phoneValid && _phone.text.isNotEmpty
              ? l10n.authInvalidPhoneNumber
              : null,
          sendError: codeSent ? null : sendError,
          onCountryChanged: (code) =>
              ref.read(authControllerProvider.notifier).setCountryCode(code),
          onPhoneChanged: (_) {
            ref.read(authControllerProvider.notifier).clearSendOtpErrorIfIdle();
            setState(() => _touched = true);
          },
          onSend: _send,
          onGetCatch: _getCatch,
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
