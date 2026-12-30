import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet that asks for one piece of text (a note or a tag) and pops it,
/// trimmed, when the host saves; null when they close it.
///
/// With [onSave] it stays open while the text saves and pops only once that
/// worked, so a failure keeps what the host typed.
class HostPeopleTextSheet extends StatefulWidget {
  const HostPeopleTextSheet({
    super.key,
    required this.title,
    required this.fieldTitle,
    required this.saveLabel,
    this.placeholder,
    this.initialValue,
    this.onSave,
    this.maxLength,
    this.lines = 1,
  });

  final String title;
  final String fieldTitle;
  final String saveLabel;
  final String? placeholder;

  /// The text being changed; Save waits until it differs.
  final String? initialValue;

  /// Saves the text; false when it did not work.
  final Future<bool> Function(String value)? onSave;
  final int? maxLength;

  /// The field grows to this many lines; one is a single-line field.
  final int lines;

  @override
  State<HostPeopleTextSheet> createState() => _HostPeopleTextSheetState();
}

class _HostPeopleTextSheetState extends State<HostPeopleTextSheet> {
  late final _controller = TextEditingController(text: widget.initialValue);
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _canSave {
    final value = _controller.text.trim();
    return !_saving && value.isNotEmpty && value != widget.initialValue;
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final value = _controller.text.trim();
    final save = widget.onSave;
    if (save != null) {
      setState(() => _saving = true);
      final saved = await save(value);
      if (!mounted) return;
      setState(() => _saving = false);
      // Closed by hand meanwhile: a pop would take the page under it.
      if (!saved || ModalRoute.isCurrentOf(context) != true) return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.standard(
      title: widget.title,
      footer: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => CatchButton.sheet(
          label: widget.saveLabel,
          role: CatchButtonEmphasis.commit,
          status: _saving ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: _canSave ? () => unawaited(_save()) : null,
        ),
      ),
      child: CatchFieldLanes.single(
        child: CatchField.input(
          copy: catchFieldCopy(l10n),
          title: widget.fieldTitle,
          contractExemption: 'Free text the host types for a People record.',
          controller: _controller,
          placeholder: widget.placeholder,
          autofocus: true,
          maxLength: widget.maxLength,
          minLines: widget.lines,
          maxLines: widget.lines,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: widget.lines == 1 ? (_) => unawaited(_save()) : null,
        ),
      ),
    );
  }
}
