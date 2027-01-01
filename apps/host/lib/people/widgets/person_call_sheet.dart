import 'dart:async';

import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How a phone call went, and what to remember from it.
typedef HostPersonCall = ({HostCustomerOutreachOutcome outcome, String? note});

/// Logs a phone call: how it went and an optional note. It stays open while
/// [onSave] runs and pops true once that worked.
class HostPersonCallSheet extends StatefulWidget {
  const HostPersonCallSheet({super.key, required this.onSave});

  /// Saves the call; what it throws shows over the button.
  final Future<void> Function(HostPersonCall call) onSave;

  @override
  State<HostPersonCallSheet> createState() => _HostPersonCallSheetState();
}

enum _CallField { outcome, note }

final _limits = <Object, CatchFieldLimits>{
  // No contract: the answers are the server's own list.
  _CallField.outcome: const CatchFieldLimits(required: true),
  _CallField.note: CatchContractConstraints
      .recordOrganizerContactOutreachCallablePayloadNote
      .limits
      .whenGiven,
};

class _HostPersonCallSheetState extends State<HostPersonCallSheet>
    with HostPeopleSheetSaving {
  /// The outcomes offered; `attempted` says less than any of them.
  static const _outcomes = [
    HostCustomerOutreachOutcome.reached,
    HostCustomerOutreachOutcome.noAnswer,
    HostCustomerOutreachOutcome.leftMessage,
    HostCustomerOutreachOutcome.wrongContact,
  ];

  HostCustomerOutreachOutcome? _outcome;
  String _note = '';

  void _save(HostCustomerOutreachOutcome outcome) {
    final note = _note.trim();
    unawaited(
      save(
        () =>
            widget.onSave((outcome: outcome, note: note.isEmpty ? null : note)),
        result: (_) => true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final outcome = _outcome;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchControlField(
                label: l10n.hostPeopleCallOutcome,
                child: CatchAnswerInput<HostCustomerOutreachOutcome>(
                  options: [
                    for (final outcome in _outcomes)
                      CatchOption(
                        value: outcome,
                        label: hostPersonCallOutcome(l10n, outcome),
                      ),
                  ],
                  value: outcome,
                  onChanged: (picked) => setState(() => _outcome = picked),
                ),
              ),
              CatchTextField.paragraph(
                key: const ValueKey<String>('host-person-call-note'),
                field: _CallField.note,
                label: l10n.hostPeopleNoteField,
                optional: true,
                example: l10n.hostPeopleNotesNote,
                value: _note,
                onChanged: (note) => setState(() => _note = note),
              ),
            ],
          ),
        ],
        title: l10n.hostPeopleLogCall,
        error: saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-person-call-save'),
          label: l10n.hostOrganizerProfileSave,
          loading: saving,
          onPressed: outcome == null ? null : () => _save(outcome),
        ),
      ),
    );
  }
}
