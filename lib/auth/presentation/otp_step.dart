import 'dart:async';

import 'package:catch_dating_app/auth/presentation/auth_form_keys.dart';
import 'package:catch_dating_app/auth/presentation/auth_page_presentation.dart';
import 'package:catch_dating_app/auth/presentation/auth_step_screen.dart';
import 'package:catch_dating_app/auth/presentation/host_auth_card.dart';
import 'package:catch_dating_app/pages/sign_in/auth_controller.dart';
import 'package:catch_dating_app/pages/sign_in/auth_input.dart';
import 'package:catch_dating_app/pages/sign_in/auth_presentation_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OtpStep extends ConsumerStatefulWidget {
  const OtpStep({
    super.key,
    this.presentation = AuthPagePresentation.standalone,
    this.initialCode = '',
    this.initialSecondsUntilResend,
  });

  final AuthPagePresentation presentation;
  final String initialCode;
  final int? initialSecondsUntilResend;

  @override
  ConsumerState<OtpStep> createState() => _OtpStepState();
}

class _OtpStepState extends ConsumerState<OtpStep> {
  late final TextEditingController _otpController;
  Timer? _resendTimer;
  late int _secondsUntilResend;

  @override
  void initState() {
    super.initState();
    _otpController = TextEditingController(text: widget.initialCode);
    _secondsUntilResend =
        widget.initialSecondsUntilResend ??
        AuthOtpEntryViewState.resendCooldown.inSeconds;
    _resendTimer = _createResendTimer();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  void _submit(String code) {
    if (AuthInput.isCompleteOtpCode(code)) {
      if (ref.read(AuthController.verifyOtpMutation).isPending) return;

      unawaited(
        AuthController.verifyOtpMutation
            .run(ref, (tx) async {
              await tx.get(authControllerProvider.notifier).verifyOtp(code);
            })
            .catchError((Object _) {}),
      );
    }
  }

  void _handleCodeChanged(String value) {
    if (!ref.read(AuthController.verifyOtpMutation).isPending) {
      AuthController.verifyOtpMutation.reset(ref);
    }
    setState(() {});
    if (AuthInput.isCompleteOtpCode(value)) _submit(value);
  }

  void _resendOtp() {
    final data = ref.read(authControllerProvider);
    final phoneNumber = data.phoneNumber;
    final countryCode = data.countryCode;
    if (_secondsUntilResend > 0 || phoneNumber.isEmpty) {
      return;
    }

    _otpController.clear();
    AuthController.verifyOtpMutation.reset(ref);
    AuthController.sendOtpMutation.reset(ref);
    _restartResendCooldown();

    AuthController.sendOtpMutation.run(ref, (tx) async {
      await tx
          .get(authControllerProvider.notifier)
          .sendOtp(phoneNumber, countryCode);
    });
  }

  void _restartResendCooldown() {
    _resendTimer?.cancel();
    setState(
      () =>
          _secondsUntilResend = AuthOtpEntryViewState.resendCooldown.inSeconds,
    );
    _resendTimer = _createResendTimer();
  }

  Timer _createResendTimer() {
    return Timer.periodic(CatchMotion.authOtpCooldownTick, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_secondsUntilResend <= 1) {
        timer.cancel();
        setState(() => _secondsUntilResend = 0);
        return;
      }

      setState(() => _secondsUntilResend--);
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(authControllerProvider);
    final verifyMutation = ref.watch(AuthController.verifyOtpMutation);
    final sendMutation = ref.watch(AuthController.sendOtpMutation);
    final viewState = AuthOtpEntryViewState.from(
      data: data,
      otpCode: _otpController.text,
      secondsUntilResend: _secondsUntilResend,
      isVerifyPending: verifyMutation.isPending,
      isSendPending: sendMutation.isPending,
    );
    final t = CatchTokens.of(context);
    final l10n = context.l10n;
    final resendStatus = l10n.authResendCountdownStatus(
      minutes: viewState.secondsUntilResend ~/ 60,
      seconds: (viewState.secondsUntilResend % 60).toString().padLeft(2, '0'),
    );

    if (widget.presentation == AuthPagePresentation.hostInline) {
      final verifyError = verifyMutation.hasError
          ? appErrorMessage(
              (verifyMutation as MutationError).error,
              l10n: l10n,
              context: AppErrorContext.auth,
            )
          : null;
      final resendLabel = viewState.isSendPending
          ? l10n.authHostSendingCodeAction
          : viewState.secondsUntilResend > 0
          ? l10n.authHostResendCountdownAction(
              minutes: viewState.secondsUntilResend ~/ 60,
              seconds: (viewState.secondsUntilResend % 60).toString().padLeft(
                2,
                '0',
              ),
            )
          : l10n.authHostResendCodeAction;

      final countryIso = countryIsoForDialCode(data.countryCode);
      final reflowPhoneSummary =
          MediaQuery.textScalerOf(context).scale(1) >= 1.6;
      final phoneIdentity = Row(
        children: [
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          Image.asset(
            'flags/${countryIso.toLowerCase()}.png',
            package: 'country_code_picker',
            width: CatchSpacing.s6,
          ),
          gapW8,
          CatchText(
            data.countryCode,
            variant: CatchTextVariant.bodyInput,
            tone: CatchTextTone.primary,
          ),
          gapW8,
          SizedBox(
            height: CatchSpacing.s6,
            // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
            child: VerticalDivider(
              width: CatchStroke.emphasis,
              thickness: CatchStroke.hairline,
              color: t.line2,
            ),
          ),
          gapW8,
          Expanded(
            child: CatchText(
              viewState.maskedNationalPhoneNumber.isEmpty
                  ? l10n.authYourNumber
                  : viewState.maskedNationalPhoneNumber,
              variant: CatchTextVariant.bodyInput,
              tone: CatchTextTone.primary,
              maxLines: 1,
            ),
          ),
        ],
      );
      final editNumberButton = CatchButton(
        key: AuthFormKeys.changeNumber,
        label: l10n.authHostEditNumberAction,
        semanticsLabel: l10n.authChangeNumberAction,
        onPressed: viewState.canChangeNumber
            ? () => ref
                  .read(authControllerProvider.notifier)
                  .goToStep(AuthStep.phone)
            : null,
        variant: CatchButtonVariant.secondary,
        size: CatchButtonSize.md,
        mode: CatchButtonMode.rounded,
        fullWidth: reflowPhoneSummary,
      );

      return HostAuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            CatchText(
              l10n.authOtpTitle,
              variant: CatchTextVariant.titleBar,
              tone: CatchTextTone.primary,
            ),
            gapH16,
            if (reflowPhoneSummary) ...[
              phoneIdentity,
              gapH12,
              editNumberButton,
            ] else
              Row(
                children: [
                  Expanded(child: phoneIdentity),
                  gapW8,
                  editNumberButton,
                ],
              ),
            gapH16,
            CatchCodeInput(
              semanticsLabel: context.l10n.coreCatchOtpCodeFieldSemanticLabel,
              inputKey: AuthFormKeys.otpField,
              contract: CatchContractConstraints.mobileFormStateAuthOtpCode,
              controller: _otpController,
              autofocus: viewState.shouldAutofocus,
              status: verifyError != null
                  ? CatchCodeInputStatus.error
                  : CatchCodeInputStatus.ready,
              height: CatchStartupTokens.authOtpDigitHeight,
              gap: CatchStartupTokens.authOtpDigitGap,
              onSubmitted: _submit,
              onChanged: _handleCodeChanged,
            ),
            if (verifyError != null) ...[
              gapH8,
              CatchText(
                verifyError,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.danger,
              ),
            ],
            if (sendMutation.hasError) ...[
              gapH12,
              CatchBanner.error(
                message: appErrorMessage(
                  (sendMutation as MutationError).error,
                  l10n: l10n,
                  context: AppErrorContext.auth,
                ),
              ),
            ],
            gapH12,
            if (viewState.verifyButtonLoading) ...[
              HostAuthProgressButton(label: l10n.authHostVerifyingStatus),
              gapH8,
              CatchText(
                l10n.authHostVerificationPendingHint,
                align: TextAlign.center,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ] else if (viewState.isSendPending)
              HostAuthProgressButton(
                key: AuthFormKeys.resendOtp,
                label: resendLabel,
                variant: CatchButtonVariant.secondary,
              )
            else
              CatchButton(
                key: AuthFormKeys.resendOtp,
                label: resendLabel,
                onPressed: viewState.canResend ? _resendOtp : null,
                variant: CatchButtonVariant.secondary,
                mode: CatchButtonMode.rounded,
                fullWidth: true,
              ),
          ],
        ),
      );
    }

    final verifyError = verifyMutation.hasError
        ? appErrorMessage(
            (verifyMutation as MutationError).error,
            l10n: l10n,
            context: AppErrorContext.auth,
          )
        : null;
    final changeNumber = viewState.canChangeNumber
        ? () =>
              ref.read(authControllerProvider.notifier).goToStep(AuthStep.phone)
        : null;
    return AuthStepScreen(
      onBack: changeNumber ?? () {},
      dock: CatchDock(
        key: AuthFormKeys.verify,
        primary: CatchDockAction(
          label: l10n.authVerifyAction,
          onPressed: viewState.canVerify
              ? () => _submit(_otpController.text)
              : null,
          loading: viewState.verifyButtonLoading,
        ),
      ),
      title: l10n.authOtpTitle,
      subtitle: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: CatchSpacing.s1,
        children: [
          CatchText(
            l10n.authOtpSentTo(
              phoneNumber: viewState.displayPhoneNumber.isEmpty
                  ? l10n.authYourNumber
                  : viewState.displayPhoneNumber,
            ),
            tone: CatchTextTone.secondary,
          ),
          CatchButton.text(
            key: AuthFormKeys.changeNumber,
            label: l10n.authChangeNumberAction,
            onPressed: changeNumber,
            tone: CatchButtonTone.neutral,
          ),
        ],
      ),
      children: [
        CatchCodeInput(
          semanticsLabel: context.l10n.coreCatchOtpCodeFieldSemanticLabel,
          inputKey: AuthFormKeys.otpField,
          contract: CatchContractConstraints.mobileFormStateAuthOtpCode,
          controller: _otpController,
          autofocus: viewState.shouldAutofocus,
          status: verifyError != null
              ? CatchCodeInputStatus.error
              : CatchCodeInputStatus.ready,
          onSubmitted: _submit,
          onChanged: _handleCodeChanged,
        ),
        if (verifyError != null) ...[
          gapH8,
          CatchText(
            verifyError,
            key: AuthFormKeys.otpError,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.danger,
          ),
        ],
        if (sendMutation.hasError) ...[
          gapH16,
          CatchBanner.error(
            message: appErrorMessage(
              (sendMutation as MutationError).error,
              l10n: context.l10n,
              context: AppErrorContext.auth,
            ),
          ),
        ],
        gapH16,
        Align(
          alignment: Alignment.centerLeft,
          child: viewState.canResend
              ? CatchButton.text(
                  key: AuthFormKeys.resendOtp,
                  label: l10n.authResendCodeAction,
                  onPressed: _resendOtp,
                  tone: CatchButtonTone.neutral,
                )
              : CatchText(
                  viewState.isSendPending
                      ? l10n.authSendingCodeAction
                      : resendStatus,
                  key: AuthFormKeys.resendOtp,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.tertiary,
                ),
        ),
      ],
    );
  }
}
