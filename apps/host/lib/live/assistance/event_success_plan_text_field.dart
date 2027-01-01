import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A text of the live guide that changes the plan as it is typed.
///
/// The plan tidies what it is given, so the field keeps what was typed and
/// takes another text only when the plan changes for another reason. Where the
/// text is [needed], an emptied field says so and the plan keeps the last
/// wording.
class EventSuccessPlanTextField extends StatefulWidget with CatchOutlinedField {
  const EventSuccessPlanTextField({
    super.key,
    required this.label,
    required this.value,
    required this.limits,
    required this.onChanged,
    this.help,
    this.needed = true,
    this.neededMessage,
    this.lines = 1,
  });

  final String label;
  final String value;
  final CatchFieldLimits limits;

  /// Null locks the field.
  final ValueChanged<String>? onChanged;
  final String? help;
  final bool needed;

  /// What an emptied field says; null says that the last wording stays.
  final String? neededMessage;

  /// More than one is a paragraph.
  final int lines;

  @override
  State<EventSuccessPlanTextField> createState() =>
      _EventSuccessPlanTextFieldState();
}

class _EventSuccessPlanTextFieldState extends State<EventSuccessPlanTextField> {
  late String _text = widget.value;

  @override
  void didUpdateWidget(covariant EventSuccessPlanTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        widget.value.trim() != _text.trim()) {
      _text = widget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.needed && _text.trim().isEmpty
        ? widget.neededMessage ?? context.l10n.eventSuccessSetupTextKept
        : null;
    final onChanged = widget.onChanged == null ? null : _change;
    return CatchFormScope(
      limits: {EventSuccessPlanTextField: widget.limits},
      child: widget.lines > 1
          ? CatchTextField.paragraph(
              // No contract: whoever names the text hands in its limits.
              field: EventSuccessPlanTextField,
              label: widget.label,
              value: _text,
              help: widget.help,
              error: error,
              lines: widget.lines,
              onChanged: onChanged,
            )
          : CatchTextField(
              // No contract: whoever names the text hands in its limits.
              field: EventSuccessPlanTextField,
              label: widget.label,
              value: _text,
              help: widget.help,
              error: error,
              onChanged: onChanged,
            ),
    );
  }

  void _change(String text) {
    setState(() => _text = text);
    if (!widget.needed || text.trim().isNotEmpty) widget.onChanged!(text);
  }
}
