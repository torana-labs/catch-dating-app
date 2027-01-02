import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_visibility_scope.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether what is typed can be selected, which a code of single digits can't.
enum CatchTextInputMode { editable, editableWithoutSelection }

/// Whether the native field inherits its decoration's enabled state or overrides it.
enum CatchTextInputStatus { inherited, enabled, disabled }

/// Whether the platform text control conceals entered characters.
enum CatchTextInputVariant { plain, obscured }

/// Canonical low-level text-entry primitive.
///
/// Feature-facing fields should use `CatchTextField`. Specialized composites such
/// as search and OTP use this primitive so raw platform text controls remain
/// centralized in this shared primitive.
class CatchTextInput extends StatelessWidget {
  const CatchTextInput({
    super.key,
    required this.controller,
    this.inputKey,
    this.mode = CatchTextInputMode.editable,
    this.variant = CatchTextInputVariant.plain,
    this.focusNode,
    this.autofocus = false,
    this.status = CatchTextInputStatus.inherited,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.textAlign = TextAlign.start,
    this.textAlignVertical,
    this.autofillHints,
    this.inputFormatters,
    this.decoration = const InputDecoration(),
    this.style,
    this.cursorColor,
    this.showCursor,
    this.onSubmitted,
    this.onChanged,
    this.onTapOutside,
  });

  final TextEditingController controller;
  final Key? inputKey;
  final CatchTextInputMode mode;
  final CatchTextInputVariant variant;
  final FocusNode? focusNode;
  final bool autofocus;
  final CatchTextInputStatus status;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final TextAlign textAlign;
  final TextAlignVertical? textAlignVertical;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final InputDecoration decoration;
  final TextStyle? style;
  final Color? cursorColor;
  final bool? showCursor;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final void Function(PointerDownEvent)? onTapOutside;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: inputKey,
      obscureText: variant == CatchTextInputVariant.obscured,
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: switch (status) {
        CatchTextInputStatus.inherited => null,
        CatchTextInputStatus.enabled => true,
        CatchTextInputStatus.disabled => false,
      },
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      // What is typed in capitals or hidden is a code, never a word to correct.
      autocorrect:
          variant == CatchTextInputVariant.plain &&
          textCapitalization != TextCapitalization.characters,
      // A field asked only for its least height grows as it is written in.
      maxLines: (maxLines ?? 0) < (minLines ?? 0) ? null : maxLines,
      minLines: minLines,
      maxLength: maxLength,
      textAlign: textAlign,
      textAlignVertical: textAlignVertical,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      decoration: decoration,
      style: style,
      cursorColor: cursorColor,
      // The field scrolls into view clear of a dock over the page's end, not
      // just inside the viewport under it.
      scrollPadding:
          const EdgeInsets.all(CatchSpacing.s5) +
          EdgeInsets.only(
            bottom: CatchFieldVisibilityScope.bottomObstructionOf(context),
          ),
      enableInteractiveSelection: mode == CatchTextInputMode.editable,
      showCursor: showCursor,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      onTapOutside: onTapOutside,
    );
  }
}
