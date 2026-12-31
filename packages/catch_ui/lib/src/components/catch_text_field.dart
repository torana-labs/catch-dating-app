import 'package:catch_ui/src/components/catch_field_divider_geometry.dart';
import 'package:catch_ui/src/components/catch_field.dart';
import 'package:catch_ui/src/components/catch_form_scope.dart';
import 'package:catch_ui/src/components/catch_text_entry.dart';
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
    this.entry = CatchTextEntry.sentence,
    this.onDone,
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
    this.lines = 3,
  }) : entry = CatchTextEntry.sentence,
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
  final CatchTextEntry entry;
  final int lines;

  /// The keyboard's done key, when it does something.
  final ValueChanged<String>? onDone;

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
      textInputAction: paragraph ? TextInputAction.newline : null,
      prefixText: entry == CatchTextEntry.handle ? '@' : null,
      keyboardType: switch (entry) {
        CatchTextEntry.email => TextInputType.emailAddress,
        CatchTextEntry.web => TextInputType.url,
        CatchTextEntry.code => TextInputType.visiblePassword,
        _ => paragraph ? TextInputType.multiline : TextInputType.text,
      },
      textCapitalization: switch (entry) {
        CatchTextEntry.sentence => TextCapitalization.sentences,
        CatchTextEntry.name => TextCapitalization.words,
        _ => TextCapitalization.none,
      },
      autofillHints: switch (entry) {
        CatchTextEntry.email => const [AutofillHints.email],
        CatchTextEntry.web => const [AutofillHints.url],
        _ => null,
      },
    );
  }
}
