import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_checkpoint_change.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

String? assistanceCheckpointRequestCopy(
  AppLocalizations l10n,
  AssistanceCheckpointRequest? request,
) {
  if (request == null) return null;
  final deadline = assistanceCheckpointDeadline(request);
  return switch (request.state) {
    AssistanceCheckpointRequestState.awaitingReport =>
      l10n.eventAssistanceCheckpointDue(deadline: deadline),
    AssistanceCheckpointRequestState.overdue =>
      l10n.eventAssistanceCheckpointOverdue(deadline: deadline),
    AssistanceCheckpointRequestState.discrepancy =>
      l10n.eventAssistanceCheckpointDiscrepancy,
    AssistanceCheckpointRequestState.complete =>
      l10n.eventAssistanceCheckpointComplete,
    AssistanceCheckpointRequestState.closedOut =>
      l10n.eventAssistanceCheckpointClosedOut,
    AssistanceCheckpointRequestState.sourceUnavailable =>
      l10n.eventAssistanceCheckpointSetupChanged,
  };
}

/// Sat 12 Dec · 6:30 PM
String assistanceCheckpointDeadline(AssistanceCheckpointRequest request) {
  final due = DateTime.fromMillisecondsSinceEpoch(request.dueAt);
  return '${AppTimeFormatters.weekdayDayMonth(due)} · '
      '${AppTimeFormatters.time(due)}';
}

enum _CheckpointField { correction }

final _checkpointLimits = <Object, CatchFieldLimits>{
  _CheckpointField.correction: CatchContractConstraints
      .recordEventAssistanceCheckpointCallablePayloadCommandPayloadCorrectionReason
      .limits,
};

/// Who has been seen at a stop. The live and the practice sheet share it.
class EventAssistanceCheckpointForm extends StatefulWidget {
  const EventAssistanceCheckpointForm({
    super.key,
    required this.availability,
    required this.names,
    required this.phase,
    required this.contextMessage,
    required this.canReport,
    required this.onConfirm,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.submittedObservation,
    this.error,
    this.requestMessage,
    this.onManageRequest,
  });
  final AssistanceCheckpointAvailability availability;
  final Map<String, String> names;
  final EventAssistancePhase phase;

  /// The group and the trip it left on.
  final String contextMessage;
  final bool canReport;
  final AssistanceCheckpointObservation? submittedObservation;
  final Object? error;

  /// Where the check someone asked for stands, and how to finish it.
  final String? requestMessage;
  final VoidCallback? onManageRequest;
  final ValueChanged<AssistanceCheckpointObservation> onConfirm;
  final VoidCallback onRetry, onReload, onDone;
  @override
  State<EventAssistanceCheckpointForm> createState() =>
      _EventAssistanceCheckpointFormState();
}

class _EventAssistanceCheckpointFormState
    extends State<EventAssistanceCheckpointForm> {
  late Set<String> _selected =
      widget.submittedObservation?.accountedFor.toSet() ?? _seen;
  late String _reason = widget.submittedObservation?.correctionReason ?? '';

  /// Who was marked before.
  Set<String> get _seen => switch (widget.availability) {
    AssistanceCheckpointRoster(:final members) => {
      for (final member in members)
        if (member.accountedFor) member.attendeeId,
    },
    AssistanceCheckpointUnavailable() => {},
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final available = widget.availability;
    final roster = available is AssistanceCheckpointRoster ? available : null;
    final ready = widget.phase == EventAssistancePhase.ready;
    final saved = widget.phase == EventAssistancePhase.saved;
    final selected = saved ? _seen : _selected;
    final correcting = _seen.difference(selected).isNotEmpty;
    final reason = _reason.trim();
    // Another sheet takes over only while nothing here waits for an answer.
    final canManage =
        widget.phase != EventAssistancePhase.submitting &&
        widget.phase != EventAssistancePhase.retryRequired;
    return CatchFormScope(
      limits: _checkpointLimits,
      child: EventAssistanceDecisionSheet(
        [
          CatchSection(
            footer: roster == null || roster.members.isEmpty
                ? null
                : CatchText(
                    l10n.eventAssistanceCheckpointBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              if (roster != null)
                CatchFactRow(
                  label: roster.label,
                  value: roster.members.isEmpty
                      ? l10n.eventAssistanceCheckpointEmptyRoster
                      : l10n.eventAssistanceCheckpointSelected(
                          count: selected.length,
                          total: roster.members.length,
                        ),
                ),
              if (widget.requestMessage case final message?)
                if (widget.onManageRequest case final manage?)
                  CatchLinkRow(
                    key: const ValueKey('checkpoint.manageRequest'),
                    title: l10n.eventAssistanceCheckpointRequestManage,
                    support: message,
                    onTap: () {
                      if (canManage) manage();
                    },
                  )
                else
                  CatchText(
                    message,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            ],
          ),
          if (roster != null && roster.members.isNotEmpty)
            EventAssistanceCheckpointRosterSection(
              members: roster.members,
              names: widget.names,
              selectedIds: selected,
              onChanged: !widget.canReport
                  ? null
                  : (next) {
                      if (ready) setState(() => _selected = next);
                    },
            ),
          if (correcting && !saved)
            CatchSection(
              children: [
                CatchTextField.paragraph(
                  key: const ValueKey('checkpoint.correction'),
                  field: _CheckpointField.correction,
                  label: l10n.eventAssistanceCheckpointCorrection,
                  help: l10n.eventAssistanceCheckpointCorrectionBody,
                  value: _reason,
                  onChanged:
                      ready || widget.phase == EventAssistancePhase.submitting
                      ? (value) {
                          if (ready) setState(() => _reason = value);
                        }
                      : null,
                ),
              ],
            ),
        ],
        title: l10n.eventAssistanceCheckpointTitle,
        subtitle: widget.contextMessage,
        phase: widget.phase,
        readOnly: switch (available) {
          AssistanceCheckpointRoster() =>
            widget.canReport ? null : l10n.eventAssistanceCheckpointReadOnly,
          AssistanceCheckpointUnavailable(:final reason) => switch (reason) {
            AssistanceCheckpointUnavailableReason.rosterNotRecorded =>
              l10n.eventAssistanceCheckpointNoRoster,
            AssistanceCheckpointUnavailableReason.destinationNotRecorded =>
              l10n.eventAssistanceCheckpointNoDestination,
            AssistanceCheckpointUnavailableReason.notCheckpoint =>
              l10n.eventAssistanceCheckpointNotApplicable,
            AssistanceCheckpointUnavailableReason.differentCheckpoint ||
            AssistanceCheckpointUnavailableReason.setupChanged =>
              l10n.eventAssistanceCheckpointSetupChanged,
          },
        },
        reloads: true,
        save: CatchDockAction(
          key: const ValueKey('checkpoint.confirm'),
          label: l10n.eventAssistanceCheckpointSave,
          onPressed: correcting && (reason.isEmpty || reason.length > 500)
              ? null
              : () => widget.onConfirm(
                  AssistanceCheckpointObservation(
                    _selected,
                    correctionReason: correcting ? _reason : null,
                  ),
                ),
        ),
        onRetry: widget.onRetry,
        onReload: widget.onReload,
        onDone: widget.onDone,
        error: widget.error,
        unconfirmed: l10n.eventAssistanceCheckpointUnconfirmed,
        changed: l10n.eventAssistanceCheckpointChanged,
      ),
    );
  }
}
