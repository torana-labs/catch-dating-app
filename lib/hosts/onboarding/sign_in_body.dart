import 'package:catch_dating_app/auth/presentation/auth_step_screen.dart';
import 'package:catch_dating_app/pages/startup/splash_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Host sign-in on one screen. The wordmark holds the brand band where the
/// launch screen left it; the promise sits under it, and the form sits low,
/// where the keyboard lifts it. Once a code is on its way the number settles
/// into a row with Change and six boxes open under it; the sixth digit signs
/// in. As [entrance] runs, everything but the wordmark rises in, one block
/// after another.
class HostSignInBody extends StatelessWidget {
  const HostSignInBody({
    super.key,
    required this.countryCode,
    required this.phoneController,
    required this.canSend,
    required this.sending,
    required this.onCountryChanged,
    required this.onPhoneChanged,
    required this.onSend,
    required this.onGetCatch,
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

  // The promise's two lines, the form and the way to the guest app.
  static const _blocks = 4;

  /// How long [entrance] should take to bring in every block.
  static final entranceDuration =
      CatchMotion.authContentEntrance +
      CatchMotion.authContentStagger * (_blocks - 1);

  static const phoneKey = ValueKey<String>('host-sign-in-phone');
  static const sendKey = ValueKey<String>('host-sign-in-send');
  static const legalKey = ValueKey<String>('host-sign-in-legal');
  static const codeKey = ValueKey<String>('host-code-input');
  static const changeKey = ValueKey<String>('host-code-change');
  static const resendKey = ValueKey<String>('host-code-resend');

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

  /// Opens the guest app's download page.
  final VoidCallback onGetCatch;
  final ValueChanged<Uri> onOpenLink;

  /// The Terms and the Privacy policy; one this build has no address for
  /// reads as plain text.
  final Uri? termsUri;
  final Uri? privacyUri;

  /// Shown under the field once the host has typed something unusable.
  final String? phoneError;

  /// Why the last request for a code failed.
  final String? sendError;

  /// A code is on its way: the form asks for it.
  final bool codeSent;

  /// The number the code went to, as the host reads it.
  final String displayPhoneNumber;

  /// Holds the digits typed or filled in from the message.
  final TextEditingController codeController;

  /// Zero once a new code can be asked for.
  final int secondsUntilResend;
  final bool canResend;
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
      key: const ValueKey<String>('host-sign-in-phone-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: CatchText(
            l10n.hostOnboardingSignInPhoneLabel,
            variant: CatchTextVariant.labelAction,
          ),
        ),
        gapH8,
        AuthPhoneNumberField(
          label: l10n.hostOnboardingSignInPhoneLabel,
          placeholder: l10n.hostOnboardingSignInPhonePlaceholder,
          controller: phoneController,
          countryCode: countryCode,
          onCountryChanged: onCountryChanged,
          inputKey: HostSignInBody.phoneKey,
          enabled: !sending,
          hasError: phoneError != null,
          onChanged: onPhoneChanged,
          onSubmitted: (_) {
            if (canSend) onSend();
          },
        ),
        for (final error in [?phoneError, ?sendError]) ...[
          gapH8,
          CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
        ],
        gapH12,
        CatchButton(
          key: HostSignInBody.sendKey,
          label: l10n.hostOnboardingSignInSendCode,
          onPressed: canSend ? onSend : null,
          status: sending ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          fullWidth: true,
        ),
        gapH12,
        AuthLegalText(
          key: HostSignInBody.legalKey,
          termsUri: termsUri,
          privacyUri: privacyUri,
          onOpen: onOpenLink,
        ),
      ],
    );

    final minutes = secondsUntilResend ~/ 60;
    final seconds = (secondsUntilResend % 60).toString().padLeft(2, '0');
    final codeForm = Column(
      key: const ValueKey<String>('host-sign-in-code-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: CatchText(
            l10n.hostOnboardingCodeSentToLabel,
            variant: CatchTextVariant.labelAction,
          ),
        ),
        gapH8,
        CatchControlSurface(
          padding: CatchInsets.hostSignInSentToRow,
          child: Row(
            children: [
              Expanded(
                child: CatchText(
                  displayPhoneNumber,
                  variant: CatchTextVariant.bodyInput,
                ),
              ),
              CatchButton(
                key: HostSignInBody.changeKey,
                label: l10n.hostOnboardingCodeChange,
                onPressed: onChangeNumber,
                variant: CatchButtonVariant.quiet,
                size: CatchButtonSize.sm,
              ),
            ],
          ),
        ),
        gapH16,
        ExcludeSemantics(
          child: CatchText(
            l10n.hostOnboardingCodeLabel,
            variant: CatchTextVariant.labelAction,
          ),
        ),
        gapH8,
        CatchCodeInput(
          semanticsLabel: l10n.hostOnboardingCodeLabel,
          inputKey: HostSignInBody.codeKey,
          contract: CatchContractConstraints.mobileFormStateAuthOtpCode,
          controller: codeController,
          autofocus: true,
          status: verifyError == null
              ? CatchCodeInputStatus.ready
              : CatchCodeInputStatus.error,
          onChanged: onCodeChanged,
          onSubmitted: onCodeSubmitted,
        ),
        for (final error in [?verifyError, ?resendError]) ...[
          gapH8,
          CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
        ],
        gapH12,
        if (verifying)
          CatchText(
            l10n.hostOnboardingCodeChecking,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          )
        else
          Row(
            children: [
              Expanded(
                child: CatchText(
                  l10n.hostOnboardingCodeResendPrompt,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ),
              if (secondsUntilResend > 0 || resending)
                CatchText(
                  l10n.hostOnboardingCodeResendCountdown(
                    minutes: minutes,
                    seconds: seconds,
                  ),
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                )
              else
                CatchButton(
                  key: HostSignInBody.resendKey,
                  label: l10n.hostOnboardingCodeResend,
                  onPressed: canResend ? onResend : null,
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                ),
            ],
          ),
      ],
    );

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StartupBrandHeader(appRole: AppRole.host),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CatchLayout.maxContentWidth,
                    ),
                    child: Padding(
                      padding: CatchInsets.hostSignInBody,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CatchRevealViewport(
                            animation: blocks[0],
                            child: Semantics(
                              header: true,
                              child: CatchText(
                                l10n.hostOnboardingSignInTitle,
                                variant: CatchTextVariant.displaySection,
                              ),
                            ),
                          ),
                          gapH8,
                          CatchRevealViewport(
                            animation: blocks[1],
                            child: CatchText(
                              l10n.hostOnboardingSignInLead,
                              tone: CatchTextTone.secondary,
                            ),
                          ),
                          gapH24,
                          const Spacer(),
                          CatchRevealViewport(
                            animation: blocks[2],
                            child: AnimatedSwitcher(
                              duration: CatchMotion.pageStep,
                              switchInCurve: CatchMotion.standardCurve,
                              switchOutCurve: CatchMotion.standardCurve,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.bottomCenter,
                                children: [...previous, ?current],
                              ),
                              child: codeSent ? codeForm : phoneForm,
                            ),
                          ),
                          if (!codeSent) ...[
                            gapH24,
                            CatchRevealViewport(
                              animation: blocks[3],
                              child: CatchStack(
                                direction: CatchStackDirection.row,
                                gap: CatchStackGap.g8,
                                justify: CatchStackJustify.center,
                                align: CatchStackAlign.center,
                                wrap: true,
                                children: [
                                  CatchText(
                                    l10n.hostOnboardingSignInGuestPrompt,
                                    variant: CatchTextVariant.bodySmall,
                                    tone: CatchTextTone.secondary,
                                  ),
                                  CatchButton(
                                    label: l10n.hostOnboardingSignInGetCatch,
                                    onPressed: onGetCatch,
                                    variant: CatchButtonVariant.quiet,
                                    size: CatchButtonSize.sm,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
