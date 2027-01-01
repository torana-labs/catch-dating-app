import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A text of the live guide that changes the plan as it is typed.
///
/// The plan tidies what it is given and may hear of a save late, or hear that
/// it failed. So while someone types, the field keeps what was typed and takes
/// another text only when the plan changes for another reason. Where the text
/// is [needed], an emptied field says so, and the plan goes back to the wording
/// it had before the typing began, which the field shows again once it is left.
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

  /// The wording before this round of typing, and every text typed since.
  late String _before = widget.value;
  final Set<String> _typed = {};
  bool _typing = false;

  @override
  void didUpdateWidget(covariant EventSuccessPlanTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final value = widget.value.trim();
    if (oldWidget.value == widget.value || value == _text.trim()) return;
    if (_typing && (value == _before.trim() || _typed.contains(value))) return;
    _text = widget.value;
    _before = widget.value;
    _typed.clear();
  }

  void _focusChanged(bool focused) {
    _typing = focused;
    _typed.clear();
    if (focused) {
      _before = widget.value;
    } else if (widget.needed && _text.trim().isEmpty) {
      setState(() => _text = _before);
    } else if (_text.trim() != widget.value.trim()) {
      // The last save of it failed: leaving the field tries once more.
      widget.onChanged?.call(_text);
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
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: _focusChanged,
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
      ),
    );
  }

  void _change(String text) {
    setState(() => _text = text);
    _typed.add(text.trim());
    widget.onChanged!(widget.needed && text.trim().isEmpty ? _before : text);
  }
}
