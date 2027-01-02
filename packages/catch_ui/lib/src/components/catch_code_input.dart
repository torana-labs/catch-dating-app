import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_code_input_row.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_code_input_status.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Canonical editable one-time-code input with synchronized visual digits.
///
/// The visible digit boxes are token-styled, while the real platform text
/// input remains hidden so SMS autofill, paste, keyboard input, and tests keep
/// using one stable field.
class CatchCodeInput extends StatelessWidget {
  const CatchCodeInput({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    this.inputKey,
    this.status = CatchCodeInputStatus.ready,
    this.autofocus = false,
    required this.semanticsLabel,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final Key? inputKey;
  final CatchCodeInputStatus status;
  final bool autofocus;
  final String semanticsLabel;

  /// How many digits a code has.
  static const _length = 6;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      textField: true,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, child) => CatchCodeInputRow(
              length: _length,
              value: value.text,
              status: status,
              cellKeyPrefix: 'otp_digit',
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: CatchOpacity.hiddenInput,
              child: CatchTextInput(
                key: inputKey,
                controller: controller,
                autofocus: autofocus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_length),
                ],
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: CatchTextStyles.transparentInput(),
                mode: CatchTextInputMode.editableWithoutSelection,
                showCursor: false,
                onSubmitted: onSubmitted,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
