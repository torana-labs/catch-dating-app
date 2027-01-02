import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/sign_in/auth_form_keys.dart';
import 'package:catch_pages/sign_in/auth_step_screen.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _SignInField { phone }

// Onboarding copies this number into its draft, so the draft's limit holds.
final _limits = {
  _SignInField.phone:
      CatchContractConstraints.onboardingDraftDocumentPhoneNumber.limits,
};

/// Sign-in on one screen, for both apps. The wordmark heads the page with
/// one quiet way out on its line: the guest app's Look around first, or the
/// Host app's link to the guest app. Under it the number is asked for, and
/// the terms and Send code sit low, where the keyboard lifts them. Once a
/// code is on its way the number settles into a grey row with Change, six
/// boxes open under it and the sixth digit signs in. As [entrance] runs,
/// every block under the wordmark rises in, one after another.
class SignInBody extends StatelessWidget {
  const SignInBody({
    super.key,
    required this.role,
    required this.onHeaderAction,
    required this.countryCode,
    required this.phoneController,
    required this.canSend,
    required this.sending,
    required this.onCountryChanged,
    required this.onPhoneChanged,
    required this.onSend,
    required this.onPhoneSubmitted,
    required this.onOpenLink,
    required this.codeSent,
    required this.displayPhoneNumber,
    required this.codeController,
    required this.secondsUntilResend,
    required this.canResend,
    required this.resending,
    required this.verifying,
    required this.onCodeChanged,
    required this.onCodeSubmitted,
    required this.onResend,
    required this.onChangeNumber,
    this.termsUri,
    this.privacyUri,
    this.phoneError,
    this.sendError,
    this.verifyError,
    this.resendError,
    this.entrance = kAlwaysCompleteAnimation,
  });

  // The label, the form under it, and the terms with Send code.
  static const _blocks = 3;

  /// How long [entrance] should take to bring in every block.
  static final entranceDuration =
      CatchMotion.authContentEntrance +
      CatchMotion.authContentStagger * (_blocks - 1);

  /// The app signing in: the wordmark's product line and the header's way
  /// out follow it.
  final AppRole role;

  /// Look around first in the guest app; the guest app's download page in
  /// the Host app.
  final VoidCallback onHeaderAction;

  /// The dial code the number is sent with, shown in the field's chip.
  final String countryCode;
  final TextEditingController phoneController;

  /// The number has a plausible length and nothing is in flight.
  final bool canSend;

  /// The code is being requested.
  final bool sending;
  final ValueChanged<String> onCountryChanged;
  final ValueChanged<String> onPhoneChanged;
  final VoidCallback onSend;

  /// The keyboard's done key on the number, which also names a number that
  /// cannot be sent.
  final VoidCallback onPhoneSubmitted;
  final ValueChanged<Uri> onOpenLink;

  /// The Terms and the Privacy policy; one this build has no address for
  /// reads as plain text.
  final Uri? termsUri;
  final Uri? privacyUri;

  /// Shown under the field once a number that cannot be sent was submitted.
  final String? phoneError;

  /// Why the last request for a code failed.
  final String? sendError;

  /// A code is on its way: the form asks for it.
  final bool codeSent;

  /// The number the code went to, as the person reads it.
  final String displayPhoneNumber;

  /// Holds the digits typed or filled in from the message.
  final TextEditingController codeController;

  /// Zero once a new code can be asked for.
  final int secondsUntilResend;
  final bool canResend;

  /// A new code is being requested.
  final bool resending;

  /// Six digits are in and being checked.
  final bool verifying;
  final ValueChanged<String> onCodeChanged;
  final ValueChanged<String> onCodeSubmitted;
  final VoidCallback onResend;

  /// Back to the number, keeping it.
  final VoidCallback? onChangeNumber;

  /// Why the code was not accepted.
  final String? verifyError;

  /// Why a new code could not be sent.
  final String? resendError;

  /// Brings the blocks under the wordmark in; settled when complete.
  final Animation<double> entrance;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Large text stacks what otherwise shares a line, as the phone field
    // does, so neither side is squeezed.
    final reflow = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    // Each block starts one stagger after the block above it.
    final total = entranceDuration.inMicroseconds;
    final blocks = [
      for (var i = 0; i < _blocks; i++)
        entrance.drive(
          CurveTween(
            curve: Interval(
              (CatchMotion.authContentStagger * i).inMicroseconds / total,
              (CatchMotion.authContentStagger * i +
                          CatchMotion.authContentEntrance)
                      .inMicroseconds /
                  total,
            ),
          ),
        ),
    ];

    final phoneForm = Column(
      key: const ValueKey<String>('sign-in-phone-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CatchFormScope(
          limits: _limits,
          // The code goes to this number: it waits as it looks.
          child: ExcludeFocus(
            excluding: sending,
            child: AbsorbPointer(
              absorbing: sending,
              child: PhoneNumberField(
                key: AuthFormKeys.phoneField,
                field: _SignInField.phone,
                label: l10n.authPhoneFieldLabel,
                value: (dialCode: countryCode, number: phoneController.text),
                onChanged: (phone) {
                  if (phone.dialCode != countryCode) {
                    onCountryChanged(phone.dialCode);
                  }
                  if (phone.number != phoneController.text) {
                    phoneController.text = phone.number;
                    onPhoneChanged(phone.number);
                  }
                },
                autofocus: true,
                help: l10n.authPhoneHelper,
                error: phoneError,
                onDone: onPhoneSubmitted,
              ),
            ),
          ),
        ),
        if (sendError case final error?)
          CatchNotice.inline(
            title: l10n.authSendCodeFailed,
            body: error,
            tone: CatchNoticeTone.danger,
          ),
      ],
    );

    final number = CatchText(
      displayPhoneNumber,
      variant: CatchTextVariant.bodyInput,
      maxLines: 1,
      numeric: true,
    );
    final change = CatchButton(
      key: AuthFormKeys.changeNumber,
      label: l10n.authChangeNumberAction,
      onPressed: onChangeNumber,
      variant: CatchButtonVariant.quiet,
    );
    final minutes = secondsUntilResend ~/ 60;
    final seconds = (secondsUntilResend % 60).toString().padLeft(2, '0');
    final status = verifying
        ? l10n.authSigningIn
        : resending
        ? l10n.authSendingCodeAction
        : secondsUntilResend > 0
        ? l10n.authResendCountdownStatus(minutes: minutes, seconds: seconds)
        : null;
    final codeForm = Column(
      key: const ValueKey<String>('sign-in-code-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The number, read-only on the grey block, where its field stood.
        CatchControlField(
          label: l10n.authPhoneFieldLabel,
          child: CatchSurface(
            padding: CatchSurfacePadding.none,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CatchControlMetrics.mdMinHeight,
              ),
              child: Padding(
                padding: CatchInsets.signInSentToRow,
                child: reflow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [number, change],
                      )
                    : Row(
                        children: [
                          Expanded(child: number),
                          change,
                        ],
                      ),
              ),
            ),
          ),
        ),
        gapH8,
        CatchCodeInput(
          semanticsLabel: l10n.coreCatchOtpCodeFieldSemanticLabel,
          inputKey: AuthFormKeys.otpField,
          controller: codeController,
          autofocus: true,
          status: verifyError == null
              ? CatchCodeInputStatus.ready
              : CatchCodeInputStatus.error,
          onChanged: onCodeChanged,
          onSubmitted: onCodeSubmitted,
        ),
        if (verifyError case final error?) ...[
          gapH8,
          CatchNotice.inline(
            key: AuthFormKeys.otpError,
            body: error,
            tone: CatchNoticeTone.danger,
          ),
        ],
        if (resendError case final error?) ...[
          gapH8,
          CatchNotice.inline(
            title: l10n.authSendCodeFailed,
            body: error,
            tone: CatchNoticeTone.danger,
          ),
        ],
        gapH12,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: status == null
              ? CatchButton(
                  key: AuthFormKeys.resendOtp,
                  label: l10n.authResendCodeAction,
                  onPressed: canResend ? onResend : null,
                  variant: CatchButtonVariant.quiet,
                )
              : CatchText(
                  status,
                  key: AuthFormKeys.codeStatus,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
        ),
      ],
    );

    final title = role.isHost ? l10n.appTitleHost : l10n.appTitleConsumer;
    final space = title.indexOf(' ');
    // The wordmark heads the screen at a section display line's size, larger
    // than a top bar's. On a cold start the launch screen's wordmark lands
    // here: the target hides this one until it has.
    final wordmark = StartupBrandTarget(
      color: CatchTokens.of(context).ink,
      hostColor: CatchTokens.of(context).deepCoral,
      child: CatchWordmark(
        label: space < 0 ? title : title.substring(0, space),
        subBrand: space < 0 ? null : title.substring(space + 1),
        fontSize:
            CatchTextVariant.displaySection
                .style(CatchRootScope.sizeClassOf(context))
                .fontSize ??
            CatchWordmark.defaultFontSize,
      ),
    );
    final headerAction = CatchButton(
      key: AuthFormKeys.headerAction,
      label: role.isHost
          ? l10n.hostOnboardingSignInGetCatch
          : l10n.authLookAroundAction,
      onPressed: onHeaderAction,
      variant: CatchButtonVariant.quiet,
    );

    // A new host reads what the app does and that it starts free. It stays
    // through the code step, so nothing under the wordmark moves.
    final pitch = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        gapH8,
        CatchText(
          l10n.hostOnboardingSignInPitch,
          key: AuthFormKeys.hostPitch,
          tone: CatchTextTone.secondary,
        ),
      ],
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CatchLayout.maxContentWidth,
        ),
        child: Padding(
          padding: CatchInsets.signInBody,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: CatchLayout.topBarHeight,
                ),
                child: reflow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [wordmark, headerAction],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: wordmark,
                            ),
                          ),
                          headerAction,
                        ],
                      ),
              ),
              if (role.isHost)
                CatchRevealViewport(animation: blocks[0], child: pitch),
              gapH24,
              CatchRevealViewport(
                animation: blocks[1],
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : CatchMotion.pageStep,
                  switchInCurve: CatchMotion.standardCurve,
                  switchOutCurve: CatchMotion.standardCurve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: codeSent ? codeForm : phoneForm,
                ),
              ),
              gapH24,
              const Spacer(),
              if (!codeSent)
                CatchRevealViewport(
                  animation: blocks[2],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AuthLegalText(
                        key: AuthFormKeys.legal,
                        termsUri: termsUri,
                        privacyUri: privacyUri,
                        onOpen: onOpenLink,
                      ),
                      gapH12,
                      CatchButton(
                        key: AuthFormKeys.sendCode,
                        label: l10n.authSendCodeAction,
                        onPressed: canSend ? onSend : null,
                        status: sending
                            ? CatchButtonStatus.loading
                            : CatchButtonStatus.idle,
                        fullWidth: true,
                      ),
                    ],
                  ),
                ),
              // The frame clears the inset below; this is the page's foot.
              const CatchScrollTerminalGap(includeSafeArea: false),
            ],
          ),
        ),
      ),
    );
  }
}
