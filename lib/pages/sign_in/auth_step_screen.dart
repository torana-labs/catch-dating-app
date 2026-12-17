import 'dart:math' as math;

import 'package:catch_dating_app/pages/sign_in/auth_input.dart';
import 'package:catch_dating_app/pages/sign_in/phone_step.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart' as app_router;
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One step of the app's sign-in: back at the top, a display title over its
/// explanation, the step's controls, and the step's one action pinned in the
/// dock above the keyboard. White ground, the Welcome surface's colour.
class AuthStepScreen extends StatelessWidget {
  const AuthStepScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.dock,
    required this.onBack,
  });

  static const titleKey = ValueKey<String>('auth-step-title');

  final String title;
  final Widget subtitle;
  final List<Widget> children;
  final CatchDock dock;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(onPressed: onBack),
        ),
        dock: dock,
        body: Padding(
          padding: CatchInsets.authStepBody,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CatchLayout.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: CatchText(
                      title,
                      key: titleKey,
                      variant: CatchTextVariant.displaySection,
                    ),
                  ),
                  gapH8,
                  subtitle,
                  gapH28,
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Leaves sign-in for the screen before it, or the Welcome screen when sign-in
/// was opened directly.
void leaveAuth(BuildContext context) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop();
    return;
  }
  GoRouter.maybeOf(context)?.go(app_router.Routes.startScreen.path);
}

/// The phone number as one control, the website's phone recipe: a grey chip
/// with the dial code that opens the country list, then the national number at
/// the same size. Focus and error draw on the whole control, so the pair reads
/// as one field; the label is spoken, not shown, and the number has no counter.
class AuthPhoneNumberField extends StatefulWidget {
  const AuthPhoneNumberField({
    super.key,
    required this.label,
    required this.placeholder,
    required this.controller,
    required this.countryCode,
    required this.onCountryChanged,
    this.inputKey,
    this.enabled = true,
    this.hasError = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final String placeholder;
  final TextEditingController controller;
  final String countryCode;
  final ValueChanged<String> onCountryChanged;
  final Key? inputKey;
  final bool enabled;
  final bool hasError;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AuthPhoneNumberField> createState() => _AuthPhoneNumberFieldState();
}

class _AuthPhoneNumberFieldState extends State<AuthPhoneNumberField> {
  // Onboarding copies this number into the draft, so the draft's schema
  // limit caps the input along with the sign-in rule, whichever is lower.
  static final int _maxPhoneInputLength = math.min(
    AuthInput.maxPhoneDigits,
    CatchContractConstraints.onboardingDraftDocumentPhoneNumber.maxLength ??
        AuthInput.maxPhoneDigits,
  );

  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final country = PhoneCountryCodePicker(
      countryCode: widget.countryCode,
      enabled: widget.enabled,
      embedded: true,
      onChanged: widget.onCountryChanged,
    );
    final input = Semantics(
      label: widget.label,
      textField: true,
      child: CatchTextInput(
        key: widget.inputKey,
        controller: widget.controller,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        status: widget.enabled
            ? CatchTextInputStatus.enabled
            : CatchTextInputStatus.disabled,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(_maxPhoneInputLength),
        ],
        textAlignVertical: TextAlignVertical.center,
        style: CatchTextStyles.fieldRowValue(context, color: t.ink),
        cursorColor: t.ink,
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: CatchControlMetrics.contentPadding(
            CatchControlSurfaceSize.md,
          ),
          hintText: widget.placeholder,
          hintStyle: CatchTextStyles.fieldRowValue(context, color: t.ink3),
        ),
        onTapOutside: (_) => _focusNode.unfocus(),
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
      ),
    );
    final reflow = MediaQuery.textScalerOf(context).scale(1) >= 1.6;

    return CatchControlSurface(
      enabled: widget.enabled,
      status: widget.hasError
          ? CatchControlSurfaceStatus.error
          : _focusNode.hasFocus
          ? CatchControlSurfaceStatus.focused
          : CatchControlSurfaceStatus.resting,
      padding: EdgeInsets.zero,
      child: reflow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(alignment: Alignment.centerLeft, child: country),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: CatchField.mdControlHeight,
                  ),
                  child: Align(alignment: Alignment.centerLeft, child: input),
                ),
              ],
            )
          : Row(
              children: [
                country,
                Expanded(child: input),
              ],
            ),
    );
  }
}

/// The one terms line under the phone field, with Terms and Privacy policy
/// linked inline. A document with no configured address reads as plain text.
class AuthLegalText extends StatefulWidget {
  const AuthLegalText({
    super.key,
    required this.termsUri,
    required this.privacyUri,
    required this.onOpen,
  });

  final Uri? termsUri;
  final Uri? privacyUri;
  final ValueChanged<Uri> onOpen;

  @override
  State<AuthLegalText> createState() => _AuthLegalTextState();
}

class _AuthLegalTextState extends State<AuthLegalText> {
  // Private-use characters stand in for the links while the localized line
  // is split around them.
  static const _termsMark = '\u{E000}';
  static const _privacyMark = '\u{E001}';

  final _termsTap = TapGestureRecognizer();
  final _privacyTap = TapGestureRecognizer();

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final l10n = context.l10n;
    final linkStyle = CatchTextStyles.supporting(
      context,
      color: t.ink2,
    ).copyWith(decoration: TextDecoration.underline, decorationColor: t.ink3);
    final line = l10n.authLegalAgreementLinked(
      terms: _termsMark,
      privacy: _privacyMark,
    );

    InlineSpan link(String label, Uri? uri, TapGestureRecognizer tap) {
      if (uri == null) return TextSpan(text: label);
      tap.onTap = () => widget.onOpen(uri);
      return TextSpan(text: label, style: linkStyle, recognizer: tap);
    }

    final spans = <InlineSpan>[];
    final buffer = StringBuffer();
    for (final rune in line.runes) {
      final char = String.fromCharCode(rune);
      if (char != _termsMark && char != _privacyMark) {
        buffer.write(char);
        continue;
      }
      if (buffer.isNotEmpty) {
        spans.add(TextSpan(text: buffer.toString()));
        buffer.clear();
      }
      spans.add(
        char == _termsMark
            ? link(l10n.authLegalTermsLink, widget.termsUri, _termsTap)
            : link(l10n.authLegalPrivacyLink, widget.privacyUri, _privacyTap),
      );
    }
    if (buffer.isNotEmpty) spans.add(TextSpan(text: buffer.toString()));

    return Text.rich(
      TextSpan(children: spans),
      style: CatchTextStyles.supporting(context, color: t.ink3),
    );
  }
}
