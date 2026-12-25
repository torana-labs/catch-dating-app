import 'dart:async';

import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/pending_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How a phone call went, and what to remember from it.
typedef HostPersonCall = ({HostCustomerOutreachOutcome outcome, String? note});

/// Logs a phone call: how it went and an optional note. It stays open while
/// [onSave] runs and pops true once that worked.
class HostPersonCallSheet extends StatefulWidget {
  const HostPersonCallSheet({super.key, required this.onSave});

  /// Saves the call; false when it did not work.
  final Future<bool> Function(HostPersonCall call) onSave;

  @override
  State<HostPersonCallSheet> createState() => _HostPersonCallSheetState();
}

class _HostPersonCallSheetState extends State<HostPersonCallSheet> {
  /// The outcomes offered; `attempted` says less than any of them.
  static const _outcomes = [
    HostCustomerOutreachOutcome.reached,
    HostCustomerOutreachOutcome.noAnswer,
    HostCustomerOutreachOutcome.leftMessage,
    HostCustomerOutreachOutcome.wrongContact,
  ];

  final _note = TextEditingController();
  HostCustomerOutreachOutcome? _outcome;
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(HostCustomerOutreachOutcome outcome) async {
    if (_saving) return;
    final note = _note.text.trim();
    setState(() => _saving = true);
    // provider-graph: ownership-widget-async-callback:_HostPersonCallSheetState._save:await:widget.onSave watch CAT156 -- The page runs the write as a mutation and shows its error; the sheet holds only its busy flag and what was typed.
    final saved = await widget.onSave((
      outcome: outcome,
      note: note.isEmpty ? null : note,
    ));
    if (!mounted) return;
    setState(() => _saving = false);
    // Closed by hand meanwhile: a pop would take the page under it.
    if (!saved || ModalRoute.isCurrentOf(context) != true) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final outcome = _outcome;
    return CatchSheet.standard(
      title: PendingHostCopy.hostPeopleLogCall,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-person-call-save'),
        label: l10n.hostOrganizerProfileSave,
        role: CatchButtonEmphasis.commit,
        status: _saving ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        onPressed: outcome == null || _saving
            ? null
            : () => unawaited(_save(outcome)),
      ),
      child: CatchSection(
        dividers: CatchSectionPlacement.none,
        children: [
          CatchField<HostCustomerOutreachOutcome>.select(
            key: const ValueKey<String>('host-person-call-outcome'),
            copy: copy,
            title: PendingHostCopy.hostPeopleCallOutcome,
            contractExemption:
                'The values come from the outreach outcomes the server takes.',
            values: _outcomes,
            value: outcome,
            itemLabelBuilder: (value) => switch (value) {
              HostCustomerOutreachOutcome.reached =>
                PendingHostCopy.hostPeopleCallReached,
              HostCustomerOutreachOutcome.leftMessage =>
                PendingHostCopy.hostPeopleCallLeftMessage,
              HostCustomerOutreachOutcome.wrongContact =>
                PendingHostCopy.hostPeopleCallWrongNumber,
              HostCustomerOutreachOutcome.noAnswer ||
              HostCustomerOutreachOutcome.attempted =>
                PendingHostCopy.hostPeopleCallNoAnswer,
            },
            onChanged: (value) => setState(() => _outcome = value),
          ),
          CatchField.input(
            key: const ValueKey<String>('host-person-call-note'),
            copy: copy,
            title: l10n.hostPeopleNoteField,
            contractExemption:
                'The outreach contract takes a note of up to 500 characters.',
            controller: _note,
            labelMode: CatchFieldLabelTextMode.optional,
            placeholder: l10n.hostPeopleNotesNote,
            maxLength: 500,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
  }
}
