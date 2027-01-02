import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/components/catch_field_status.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/components/catch_text_field_mode.dart';
import 'package:catch_ui/src/foundations/catch_section_part.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Text a person types: a label over a box, with help or an error under it.
///
/// A line by default; [CatchTextField.paragraph] is for longer text and grows
/// as it fills. [value] is what the box holds, and [onChanged] hears every
/// change. How long the text may be comes from the form (`CatchFormScope`),
/// where [field] names it.
class CatchTextField extends StatelessWidget with CatchOutlinedField {
  const CatchTextField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.field,
    this.help,
    this.error,
    this.optional = false,
    this.example,
    this.mode = CatchTextFieldMode.sentence,
    this.autofocus = false,
    this.onDone,
    this.onLeave,
    this.status = CatchFieldStatus.idle,
  }) : lines = 1;

  /// Text of several sentences. It starts [lines] tall and grows to twice
  /// that, then scrolls. Its counter shows while it is being typed in.
  const CatchTextField.paragraph({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.field,
    this.help,
    this.error,
    this.optional = false,
    this.example,
    this.autofocus = false,
    this.lines = 3,
    this.onLeave,
    this.status = CatchFieldStatus.idle,
  }) : mode = CatchTextFieldMode.sentence,
       onDone = null,
       assert(lines > 1, 'One line is a CatchTextField.');

  final String label;
  final String value;

  /// Null locks the field.
  final ValueChanged<String>? onChanged;

  /// What the form calls this field; it finds the limits by it.
  final Object? field;

  /// What to know before answering. An [error] takes its place.
  final String? help;
  final String? error;

  /// Marks the label, so everything else reads as needed.
  final bool optional;

  /// An answer that shows the shape wanted, seen while the box is empty.
  final String? example;
  final CatchTextFieldMode mode;
  final int lines;

  /// Opens the keyboard with the page or sheet, when this is its first question.
  final bool autofocus;

  /// The keyboard's done key, when it does something.
  final ValueChanged<String>? onDone;

  /// The person left the field, where a field that saves by itself saves.
  final VoidCallback? onLeave;

  /// How that save goes: a spinner, then a tick, at the end of the box.
  final CatchFieldStatus status;

  @override
  Widget build(BuildContext context) {
    final limits = CatchFormScope.limitsOf(context, field);
    final paragraph = lines > 1;
    // At large text a line shows all its words on more lines.
    final wraps =
        !paragraph && MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return CatchField.input(
      title: label,
      titleMaxLines: 3,
      initialValue: value,
      onChanged: onChanged,
      onSubmitted: onDone,
      onFocusChanged: onLeave == null
          ? null
          : (focused) {
              if (!focused) onLeave!();
            },
      status: status,
      contract: limits.constraints,
      maxLength: paragraph ? limits.maxLength : null,
      labelMode: CatchFormScope.labelModeOf(
        context,
        field: field,
        optional: optional,
        empty: value.trim().isEmpty,
        error: error,
      ),
      helperText: help,
      errorText: error,
      inputHint: example,
      states: {if (onChanged == null) WidgetState.disabled},
      minLines: paragraph ? lines : null,
      maxLines: paragraph
          ? lines * 2
          : wraps
          ? null
          : 1,
      autofocus: autofocus,
      textInputAction: switch (mode) {
        _ when paragraph => TextInputAction.newline,
        CatchTextFieldMode.firstName ||
        CatchTextFieldMode.lastName => TextInputAction.next,
        _ => null,
      },
      inputVariant: mode == CatchTextFieldMode.secret
          ? CatchTextInputVariant.obscured
          : CatchTextInputVariant.plain,
      prefixText: mode == CatchTextFieldMode.handle ? '@' : null,
      keyboardType: switch (mode) {
        CatchTextFieldMode.email => TextInputType.emailAddress,
        CatchTextFieldMode.web => TextInputType.url,
        CatchTextFieldMode.digits => TextInputType.number,
        CatchTextFieldMode.dial => TextInputType.phone,
        CatchTextFieldMode.code => TextInputType.visiblePassword,
        _ => paragraph ? TextInputType.multiline : TextInputType.text,
      },
      textCapitalization: switch (mode) {
        CatchTextFieldMode.sentence => TextCapitalization.sentences,
        CatchTextFieldMode.name ||
        CatchTextFieldMode.firstName ||
        CatchTextFieldMode.lastName => TextCapitalization.words,
        CatchTextFieldMode.capitals => TextCapitalization.characters,
        _ => TextCapitalization.none,
      },
      inputFormatters: switch (mode) {
        CatchTextFieldMode.capitals => [
          TextInputFormatter.withFunction(_capitals),
        ],
        // The box draws the @, so one that is typed or pasted goes.
        CatchTextFieldMode.handle => [
          FilteringTextInputFormatter.deny(RegExp('^@+')),
        ],
        _ => null,
      },
      autofillHints: switch (mode) {
        CatchTextFieldMode.firstName => const [AutofillHints.givenName],
        CatchTextFieldMode.lastName => const [AutofillHints.familyName],
        CatchTextFieldMode.email => const [AutofillHints.email],
        CatchTextFieldMode.web => const [AutofillHints.url],
        CatchTextFieldMode.handle => const [AutofillHints.username],
        _ => null,
      },
    );
  }
}

/// A keyboard that ignores the request for capitals, such as one on a desk,
/// still types them.
TextEditingValue _capitals(TextEditingValue _, TextEditingValue typed) {
  final text = typed.text.toUpperCase();
  // A letter with no capital of one letter would move the cursor.
  return text.length == typed.text.length ? typed.copyWith(text: text) : typed;
}
