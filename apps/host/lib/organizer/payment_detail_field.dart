import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where guests' money goes, in words: typed freely, and saved only by its own
/// Save, which shows while what is typed is not what is saved. An emptied box
/// takes that way to pay away from guests, so it never saves by itself.
class HostPaymentDetailField extends StatefulWidget with CatchOutlinedField {
  const HostPaymentDetailField({
    super.key,
    required this.field,
    required this.label,
    required this.value,
    required this.typed,
    required this.onType,
    required this.onSave,
    this.saving = false,
    this.mode,
    this.problem,
    this.help,
    this.example,
  });

  /// What the form calls it; null without limits.
  final Object? field;
  final String label;

  /// What is saved now, or will be.
  final String value;

  /// What the box holds.
  final String typed;
  final ValueChanged<String> onType;

  /// Hears the text without the spaces around it. Null while nothing can be
  /// saved; typing goes on.
  final ValueChanged<String>? onSave;

  /// This detail is on its way.
  final bool saving;

  /// Null for several sentences.
  final CatchTextFieldMode? mode;

  /// What is wrong with a text, in words; null when it may be saved.
  final String? Function(String typed)? problem;
  final String? help;
  final String? example;

  @override
  State<HostPaymentDetailField> createState() => _HostPaymentDetailFieldState();
}

class _HostPaymentDetailFieldState extends State<HostPaymentDetailField> {
  String? _error;

  void _save(String text) {
    final save = widget.onSave;
    final typed = text.trim();
    if (save == null || typed == widget.value) return;
    final error = typed.isEmpty ? null : widget.problem?.call(typed);
    setState(() => _error = error);
    if (error == null) save(typed);
  }

  void _type(String typed) {
    if (_error != null) setState(() => _error = null);
    widget.onType(typed);
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final unsaved = widget.typed.trim() != widget.value;
    return CatchStack(
      align: CatchStackAlign.start,
      children: [
        if (mode == null)
          CatchTextField.paragraph(
            // No contract: the page that names it hands in its limits.
            field: widget.field,
            label: widget.label,
            value: widget.typed,
            help: widget.help,
            error: _error,
            example: widget.example,
            onChanged: _type,
          )
        else
          CatchTextField(
            // No contract: the page that names it hands in its limits.
            field: widget.field,
            label: widget.label,
            mode: mode,
            value: widget.typed,
            help: widget.help,
            error: _error,
            example: widget.example,
            onChanged: _type,
            onDone: _save,
          ),
        if (unsaved || widget.saving)
          CatchButton(
            key: const ValueKey<String>('payment-detail-save'),
            label: context.l10n.hostOrganizerProfileSave,
            semanticsLabel:
                '${context.l10n.hostOrganizerProfileSave}, '
                '${widget.label}',
            variant: CatchButtonVariant.secondary,
            status: widget.saving && !unsaved
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: widget.onSave == null ? null : () => _save(widget.typed),
          ),
      ],
    );
  }
}
