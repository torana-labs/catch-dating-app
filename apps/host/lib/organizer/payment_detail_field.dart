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
    required this.onSave,
    this.mode,
    this.problem,
    this.help,
    this.example,
  });

  /// What the form calls it; null without limits.
  final Object? field;
  final String label;

  /// What is saved now.
  final String value;

  /// Hears the text without the spaces around it. Null while nothing can be
  /// saved; typing goes on.
  final ValueChanged<String>? onSave;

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
  late String _typed = widget.value;
  String? _sent;
  String? _error;

  @override
  void didUpdateWidget(HostPaymentDetailField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value) return;
    // What is being typed stays, whatever was saved meanwhile.
    final typed = _typed.trim();
    if (typed == oldWidget.value || typed == _sent) _typed = widget.value;
  }

  void _save() {
    final save = widget.onSave;
    final typed = _typed.trim();
    if (save == null || typed == widget.value) return;
    final error = typed.isEmpty ? null : widget.problem?.call(typed);
    setState(() {
      _error = error;
      _sent = error == null ? typed : null;
    });
    if (error == null) save(typed);
  }

  void _type(String typed) => setState(() {
    _typed = typed;
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final unsaved = _typed.trim() != widget.value;
    return CatchStack(
      gap: CatchStackGap.g8,
      align: CatchStackAlign.start,
      children: [
        if (mode == null)
          CatchTextField.paragraph(
            // No contract: each detail's own save checks it.
            field: widget.field,
            label: widget.label,
            value: _typed,
            help: widget.help,
            error: _error,
            example: widget.example,
            onChanged: _type,
          )
        else
          CatchTextField(
            // No contract: each detail's own save checks it.
            field: widget.field,
            label: widget.label,
            mode: mode,
            value: _typed,
            help: widget.help,
            error: _error,
            example: widget.example,
            onChanged: _type,
            onDone: (_) => _save(),
          ),
        if (unsaved)
          CatchButton(
            key: const ValueKey<String>('payment-detail-save'),
            label: context.l10n.hostOrganizerProfileSave,
            semanticsLabel:
                '${context.l10n.hostOrganizerProfileSave}, '
                '${widget.label}',
            variant: CatchButtonVariant.secondary,
            status: widget.onSave == null && _sent == _typed.trim()
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: widget.onSave == null ? null : _save,
          ),
      ],
    );
  }
}
