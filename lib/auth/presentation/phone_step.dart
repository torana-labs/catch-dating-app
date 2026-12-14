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
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:country_code_picker/country_code_picker.dart';
// country_code_picker still builds the SDK's deprecated Material widgets, so
// its search field takes the SDK's InputDecoration and its tap target needs an
// SDK Material ancestor. Drop this import once the package moves to
// material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as legacy
    show InputDecoration, Material, MaterialType, OutlineInputBorder;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PhoneStep extends ConsumerStatefulWidget {
  const PhoneStep({
    super.key,
    this.presentation = AuthPagePresentation.standalone,
    this.initialPhoneNumber = '',
  });

  final AuthPagePresentation presentation;
  final String initialPhoneNumber;

  @override
  ConsumerState<PhoneStep> createState() => _PhoneStepState();
}

class _PhoneStepState extends ConsumerState<PhoneStep> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  var _showPhoneError = false;

  @override
  void initState() {
    super.initState();
    final storedPhoneNumber = ref.read(authControllerProvider).phoneNumber;
    _phoneController.text = storedPhoneNumber.isEmpty
        ? widget.initialPhoneNumber
        : storedPhoneNumber;
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (ref.read(AuthController.sendOtpMutation).isPending) return;
    final valid = widget.presentation == AuthPagePresentation.hostInline
        ? _formKey.currentState!.validate()
        : AuthInput.phoneNumberIssue(_phoneController.text) == null;
    if (!valid) {
      // The app's sign-in names the problem once, under the field.
      setState(() => _showPhoneError = true);
      return;
    }
    final countryCode = ref.read(authControllerProvider).countryCode;
    unawaited(
      AuthController.sendOtpMutation
          .run(ref, (tx) async {
            await tx
                .get(authControllerProvider.notifier)
                .sendOtp(_phoneController.text.trim(), countryCode);
          })
          .catchError((Object _) {}),
    );
  }

  void _openLink(Uri uri) =>
      unawaited(ref.read(externalLinkControllerProvider).openExternal(uri));

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(authControllerProvider);
    final mutation = ref.watch(AuthController.sendOtpMutation);
    final viewState = AuthPhoneEntryViewState.from(
      data: data,
      isSendPending: mutation.isPending,
    );
    final l10n = context.l10n;

    if (widget.presentation == AuthPagePresentation.hostInline) {
      final reflowPhoneInput = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
      final countrySelector = PhoneCountryCodePicker(
        countryCode: viewState.countryCode,
        enabled: viewState.requestControlsEnabled,
        embedded: true,
        onChanged: (code) {
          ref.read(authControllerProvider.notifier).setCountryCode(code);
        },
      );
      final phoneInput = CatchFieldLanes.single(
        child: CatchField.input(
          copy: catchFieldCopy(context.l10n),
          key: AuthFormKeys.phoneField,
          title: l10n.authPhoneFieldLabel,
          contract: CatchContractConstraints.onboardingDraftDocumentPhoneNumber,
          labelMode: CatchFieldLabelTextMode.hidden,
          controller: _phoneController,
          states: <WidgetState>{
            if (!viewState.requestControlsEnabled) WidgetState.disabled,
          },
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            ref.read(authControllerProvider.notifier).clearSendOtpErrorIfIdle();
            setState(() {});
          },
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(AuthInput.maxPhoneDigits),
          ],
          placeholder: reflowPhoneInput
              ? l10n.authPhoneFieldLabel
              : l10n.authPhoneFieldPlaceholder,
          variant: CatchFieldVariant.bare,
          onValidate: (value) => AuthInput.phoneNumberIssue(value) == null
              ? null
              : l10n.authInvalidPhoneNumber,
        ),
      );
      final canSubmit =
          AuthInput.phoneNumberIssue(_phoneController.text) == null &&
          viewState.requestControlsEnabled;
      return Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: HostAuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              HostAuthHeader(
                title: l10n.authHostPhoneTitle,
                subtitle: l10n.authHostPhoneSubtitle,
              ),
              gapH16,
              CatchFieldLanes.custom(
                child: CatchControlSurface(
                  enabled: viewState.requestControlsEnabled,
                  padding: EdgeInsets.zero,
                  child: reflowPhoneInput
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: countrySelector,
                            ),
                            const CatchDivider.section(),
                            phoneInput,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            countrySelector,
                            SizedBox(
                              height: CatchField.mdControlHeight,
                              // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                              child: VerticalDivider(
                                width: CatchSpacing.s1,
                                thickness: CatchStroke.hairline,
                                color: CatchTokens.of(context).line2,
                              ),
                            ),
                            Expanded(child: phoneInput),
                          ],
                        ),
                ),
              ),
              if (mutation.hasError) ...[
                gapH12,
                CatchBanner.error(
                  message: appErrorMessage(
                    (mutation as MutationError).error,
                    l10n: context.l10n,
                    context: AppErrorContext.auth,
                  ),
                ),
              ],
              gapH12,
              if (viewState.sendButtonLoading)
                HostAuthProgressButton(
                  key: AuthFormKeys.sendCode,
                  label: l10n.authHostSendingCodeAction,
                )
              else
                CatchButton(
                  key: AuthFormKeys.sendCode,
                  label: l10n.authSendCodeAction,
                  onPressed: canSubmit ? _submit : null,
                  fullWidth: true,
                  mode: CatchButtonMode.rounded,
                ),
            ],
          ),
        ),
      );
    }

    final phoneError = _showPhoneError ? l10n.authInvalidPhoneNumber : null;
    return AuthStepScreen(
      onBack: () => leaveAuth(context),
      dock: CatchDock(
        key: AuthFormKeys.sendCode,
        primary: CatchDockAction(
          label: viewState.sendButtonLoading
              ? l10n.authHostSendingCodeAction
              : l10n.authSendCodeAction,
          onPressed: viewState.requestControlsEnabled ? _submit : null,
          loading: viewState.sendButtonLoading,
        ),
      ),
      title: l10n.authPhoneTitle,
      subtitle: CatchText(
        l10n.authPhoneSubtitle,
        tone: CatchTextTone.secondary,
      ),
      children: [
        AuthPhoneNumberField(
          inputKey: AuthFormKeys.phoneField,
          label: l10n.authPhoneFieldLabel,
          placeholder: l10n.authPhoneFieldPlaceholder,
          controller: _phoneController,
          countryCode: viewState.countryCode,
          enabled: viewState.requestControlsEnabled,
          hasError: phoneError != null,
          autofocus: viewState.shouldAutofocus,
          onCountryChanged: (code) {
            ref.read(authControllerProvider.notifier).setCountryCode(code);
          },
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            ref.read(authControllerProvider.notifier).clearSendOtpErrorIfIdle();
            if (_showPhoneError) setState(() => _showPhoneError = false);
          },
        ),
        if (phoneError != null) ...[
          gapH8,
          CatchText(
            phoneError,
            key: AuthFormKeys.phoneError,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.danger,
          ),
        ],
        if (mutation.hasError) ...[
          gapH16,
          CatchBanner.error(
            message: appErrorMessage(
              (mutation as MutationError).error,
              l10n: context.l10n,
              context: AppErrorContext.auth,
            ),
          ),
        ],
        gapH16,
        AuthLegalText(
          key: const ValueKey<String>('auth-legal-notice'),
          termsUri: AppConfig.termsUrl,
          privacyUri: AppConfig.privacyPolicyUrl,
          onOpen: _openLink,
        ),
      ],
    );
  }
}

class PhoneCountryCodePicker extends StatelessWidget {
  const PhoneCountryCodePicker({
    super.key,
    required this.countryCode,
    required this.onChanged,
    this.enabled = true,
    this.embedded = false,
  });

  final String countryCode;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    final picker = CountryCodePicker(
      enabled: enabled,
      initialSelection: countryIsoForDialCode(countryCode),
      onChanged: (code) {
        final dialCode = code.dialCode;
        if (dialCode == null || dialCode.isEmpty) return;
        onChanged(dialCode);
      },
      showFlagMain: true,
      showFlagDialog: true,
      showDropDownButton: true,
      favorite: supportedCountryPickerFavorites,
      textStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      dialogTextStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      searchStyle: CatchTextStyles.bodyLead(context, color: t.ink),
      headerTextStyle: CatchTextStyles.sectionTitle(context, color: t.ink),
      dialogBackgroundColor: t.surface,
      backgroundColor: t.surface,
      barrierColor: CatchTokens.editorialBlack.withValues(
        alpha: CatchOpacity.mutedBorder,
      ),
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      boxDecoration: BoxDecoration(
        color: t.surface,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        borderRadius: BorderRadius.circular(CatchRadius.md),
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        border: Border.all(color: t.line),
      ),
      searchDecoration: legacy.InputDecoration(
        hintText: context.l10n.authSearchCountryHint,
        hintStyle: CatchTextStyles.bodyLead(context, color: t.ink2),
        filled: true,
        fillColor: t.raised,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        border: legacy.OutlineInputBorder(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderSide: BorderSide(color: t.line),
        ),
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        enabledBorder: legacy.OutlineInputBorder(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderSide: BorderSide(color: t.line),
        ),
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        focusedBorder: legacy.OutlineInputBorder(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.sm),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderSide: BorderSide(color: t.primary),
        ),
      ),
      closeIcon: Icon(CatchIcons.close, color: t.ink2),
      padding: CatchInsets.inlineHorizontal,
      margin: CatchInsets.countryCodeFlagMargin,
      flagWidth: CatchSpacing.s6,
      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
      flagDecoration: BoxDecoration(
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        borderRadius: BorderRadius.circular(CatchRadius.xs),
      ),
      builder: embedded
          ? (selected) => Padding(
              padding: CatchInsets.authCountryCodeChipMargin,
              // The website's phone chip (CatchFieldPhone): the dial code in a
              // grey block inside the field, at the number's size, with a
              // chevron that says it opens.
              child: Center(
                widthFactor: 1,
                child: SizedBox(
                  height: CatchStartupTokens.authCountryCodeChipHeight,
                  // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                  child: DecoratedBox(
                    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                    decoration: BoxDecoration(
                      color: t.tile,
                      // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                      borderRadius: BorderRadius.circular(CatchRadius.xs),
                    ),
                    child: Padding(
                      padding: CatchInsets.authCountryCodeChip,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            selected?.dialCode ?? countryCode,
                            style: CatchTextStyles.fieldRowValue(
                              context,
                              color: t.ink,
                            ),
                          ),
                          gapW2,
                          Icon(
                            CatchIcons.expand,
                            size: CatchIconSize.sm,
                            color: t.ink,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );

    // The picker's own InkWell asserts an SDK Material ancestor.
    // ignore: catch_ui_lints/catch_no_raw_surface_shell -- country_code_picker still draws with SDK Material; remove once it moves to material_ui
    final bridgedPicker = legacy.Material(
      type: legacy.MaterialType.transparency,
      child: picker,
    );

    return ConstrainedBox(
      key: AuthFormKeys.countryCode,
      constraints: embedded
          ? const BoxConstraints(minHeight: CatchField.mdControlHeight)
          : const BoxConstraints(
              minWidth: CatchLayout.countryCodeSelectorWidth,
              minHeight: CatchField.mdControlHeight,
            ),
      child: embedded
          ? IgnorePointer(ignoring: !enabled, child: bridgedPicker)
          : CatchControlSurface(
              enabled: enabled,
              padding: EdgeInsets.zero,
              child: bridgedPicker,
            ),
    );
  }
}
