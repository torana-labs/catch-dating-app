import 'dart:async';

import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
    this.initialValue = '',
    this.onSave,
    this.maxLength,
    this.lines = 1,
  });

  final String title;
  final String fieldTitle;
  final String saveLabel;
  final String? placeholder;

  /// The text being changed; Save waits until it differs.
  final String initialValue;

  /// Saves the text; what it throws shows over the button.
  final Future<void> Function(String value)? onSave;

  /// How long the server lets the text be.
  final int? maxLength;

  /// The height the field starts with; one is a single-line field.
  final int lines;

  @override
  State<HostPeopleTextSheet> createState() => _HostPeopleTextSheetState();
}

class _HostPeopleTextSheetState extends State<HostPeopleTextSheet>
    with HostPeopleSheetSaving {
  late String _text = widget.initialValue;

  void _save() {
    final text = _text.trim();
    if (text.isEmpty || text == widget.initialValue) return;
    unawaited(save(() async => widget.onSave?.call(text), result: (_) => text));
  }

  @override
  Widget build(BuildContext context) {
    final text = _text.trim();
    void typed(String text) => setState(() => _text = text);
    return CatchFormScope(
      limits: {
        HostPeopleTextSheet: CatchFieldLimits(maxLength: widget.maxLength),
      },
      child: CatchSheet.sections(
        [
          if (widget.lines == 1)
            CatchTextField(
              // No contract: what opens the sheet passes the length on.
              field: HostPeopleTextSheet,
              label: widget.fieldTitle,
              example: widget.placeholder,
              value: _text,
              onChanged: typed,
              autofocus: true,
              onDone: (_) => _save(),
            )
          else
            CatchTextField.paragraph(
              // No contract: what opens the sheet passes the length on.
              field: HostPeopleTextSheet,
              label: widget.fieldTitle,
              example: widget.placeholder,
              value: _text,
              onChanged: typed,
              autofocus: true,
              lines: widget.lines,
            ),
        ],
        title: widget.title,
        error: saveError,
        primary: CatchDockAction(
          label: widget.saveLabel,
          loading: saving,
          onPressed: text.isEmpty || text == widget.initialValue ? null : _save,
        ),
      ),
    );
  }
}
