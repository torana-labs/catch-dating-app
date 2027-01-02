import 'package:catch_ui/src/components/catch_field_input.dart';
import 'package:catch_ui/src/components/catch_text_field_mode.dart';
import 'package:catch_ui/src/components/catch_text_field_status.dart';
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
class CatchTextField extends StatefulWidget with CatchOutlinedField {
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
    this.status = CatchTextFieldStatus.idle,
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
    this.status = CatchTextFieldStatus.idle,
  }) : mode = CatchTextFieldMode.sentence,
       onDone = null,
       onLeave = null,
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
  final CatchTextFieldStatus status;

  @override
  State<CatchTextField> createState() => _CatchTextFieldState();
}

class _CatchTextFieldState extends State<CatchTextField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(CatchTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final value = widget.value;
    // A value the page didn't take leaves what was typed in the box.
    if (value != oldWidget.value && value != _controller.text) {
      _controller.text = value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final paragraph = widget.lines > 1;
    return CatchFieldInput(
      label: widget.label,
      controller: _controller,
      onChanged: widget.onChanged,
      onDone: widget.onDone,
      onLeave: widget.onLeave,
      field: widget.field,
      help: widget.help,
      error: widget.error,
      optional: widget.optional,
      example: widget.example,
      status: widget.status,
      autofocus: widget.autofocus,
      minLines: widget.lines,
      maxLines: switch (mode) {
        _ when paragraph => widget.lines * 2,
        CatchTextFieldMode.secret => 1,
        // At large text a line shows all its words on more lines.
        _ => MediaQuery.textScalerOf(context).scale(1) >= 1.5 ? null : 1,
      },
      variant: mode == CatchTextFieldMode.secret
          ? CatchTextInputVariant.obscured
          : CatchTextInputVariant.plain,
      prefix: mode == CatchTextFieldMode.handle ? '@' : null,
      action: switch (mode) {
        _ when paragraph => TextInputAction.newline,
        CatchTextFieldMode.firstName ||
        CatchTextFieldMode.lastName => TextInputAction.next,
        _ => TextInputAction.done,
      },
      keyboardType: switch (mode) {
        CatchTextFieldMode.email => TextInputType.emailAddress,
        CatchTextFieldMode.web => TextInputType.url,
        CatchTextFieldMode.digits => TextInputType.number,
        CatchTextFieldMode.dial => TextInputType.phone,
        CatchTextFieldMode.code => TextInputType.visiblePassword,
        _ => paragraph ? TextInputType.multiline : TextInputType.text,
      },
      capitalization: switch (mode) {
        CatchTextFieldMode.sentence => TextCapitalization.sentences,
        CatchTextFieldMode.name ||
        CatchTextFieldMode.firstName ||
        CatchTextFieldMode.lastName => TextCapitalization.words,
        CatchTextFieldMode.capitals => TextCapitalization.characters,
        _ => TextCapitalization.none,
      },
      formatters: switch (mode) {
        CatchTextFieldMode.capitals => [
          TextInputFormatter.withFunction(_capitals),
        ],
        // The box draws the @, so one that is typed or pasted goes.
        CatchTextFieldMode.handle => [
          FilteringTextInputFormatter.deny(RegExp('^@+')),
        ],
        _ => const [],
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
