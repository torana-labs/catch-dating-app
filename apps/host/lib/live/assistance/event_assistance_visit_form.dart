import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

String assistanceVisitLabel(
  AppLocalizations l10n,
  AssistanceVisitDisposition value,
) => switch (value) {
  AssistanceVisitDisposition.returned =>
    l10n.eventSuccessAccountabilityReturned,
  AssistanceVisitDisposition.departed =>
    l10n.eventSuccessAccountabilityDeparted,
  AssistanceVisitDisposition.unresolved =>
    l10n.eventSuccessAccountabilityUnresolved,
};

String assistanceVisitUnavailableCopy(
  AppLocalizations l10n,
  AssistanceAccountabilityUnavailableReason reason,
) => switch (reason) {
  AssistanceAccountabilityUnavailableReason.notApplicable =>
    l10n.eventAssistanceVisitNotApplicable,
  AssistanceAccountabilityUnavailableReason.notCheckedIn =>
    l10n.eventAssistanceVisitNotCheckedIn,
  AssistanceAccountabilityUnavailableReason.departureNotRecorded =>
    l10n.eventAssistanceVisitNoDeparture,
  AssistanceAccountabilityUnavailableReason.notOnDeparture =>
    l10n.eventAssistanceVisitNotOnDeparture,
  AssistanceAccountabilityUnavailableReason.visitChanged =>
    l10n.eventAssistanceVisitChanged,
  AssistanceAccountabilityUnavailableReason.setupChanged =>
    l10n.eventAssistanceVisitSetupChanged,
  AssistanceAccountabilityUnavailableReason.differentCheckpoint =>
    l10n.eventAssistanceVisitDifferentCheckpoint,
  AssistanceAccountabilityUnavailableReason.destinationNotRecorded =>
    l10n.eventAssistanceVisitNoDestination,
  AssistanceAccountabilityUnavailableReason.notCheckpoint =>
    l10n.eventAssistanceVisitNotCheckpoint,
};

/// Whether one guest came back or went home. The caller owns what was read, who
/// may decide and sending the same choice again.
class EventAssistanceVisitForm extends StatefulWidget {
  const EventAssistanceVisitForm({
    super.key,
    required this.guestName,
    required this.disposition,
    required this.phase,
    required this.onDone,
    this.submittedDisposition,
    this.readOnly,
    this.contextMessage,
    this.error,
    this.onResolve,
    this.onRetry,
    this.onReload,
  });

  final String guestName;
  final AssistanceVisitDisposition disposition;
  final AssistanceVisitDisposition? submittedDisposition;
  final EventAssistancePhase phase;

  /// Why this guest can't be marked here.
  final String? readOnly;
  final String? contextMessage;
  final Object? error;
  final ValueChanged<AssistanceVisitDisposition>? onResolve;
  final VoidCallback? onRetry, onReload;
  final VoidCallback onDone;

  @override
  State<EventAssistanceVisitForm> createState() =>
      _EventAssistanceVisitFormState();
}

class _EventAssistanceVisitFormState extends State<EventAssistanceVisitForm> {
  AssistanceVisitDisposition? _choice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = widget.phase == EventAssistancePhase.ready;
    final choice = switch (widget.phase) {
      EventAssistancePhase.ready => _choice ?? widget.disposition,
      EventAssistancePhase.saved => widget.disposition,
      _ => widget.submittedDisposition ?? _choice ?? widget.disposition,
    };
    final closed =
        widget.readOnly != null &&
        (ready || widget.phase == EventAssistancePhase.saved);
    return EventAssistanceDecisionSheet(
      [
        if (widget.contextMessage case final message?)
          CatchText(
            message,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (closed)
          CatchSection(
            children: [
              CatchFactRow(
                label: l10n.eventAssistanceVisitCurrent,
                value: assistanceVisitLabel(l10n, widget.disposition),
              ),
            ],
          )
        else
          CatchSection(
            dividers: CatchSectionPlacement.spaced,
            children: [
              for (final option in AssistanceVisitDisposition.values)
                CatchChoiceTile(
                  key: ValueKey('visit.resolve.${option.name}'),
                  variant: CatchChoiceTileVariant.row,
                  contractExemption:
                      'One outcome of the visit command, which the server '
                      'checks whole.',
                  title: switch (option) {
                    AssistanceVisitDisposition.returned =>
                      l10n.eventAssistanceVisitMarkReturned,
                    AssistanceVisitDisposition.departed =>
                      l10n.eventAssistanceVisitMarkDeparted,
                    AssistanceVisitDisposition.unresolved =>
                      l10n.eventAssistanceVisitMarkUnresolved,
                  },
                  selected: option == choice,
                  onTap: () {
                    if (ready) setState(() => _choice = option);
                  },
                ),
            ],
          ),
      ],
      title: widget.guestName,
      subtitle: l10n.eventAssistanceVisitBody,
      phase: widget.phase,
      readOnly: widget.readOnly,
      save: CatchDockAction(
        key: const ValueKey('visit.save'),
        label: l10n.eventAssistanceGroupConfirm,
        onPressed: choice == widget.disposition || widget.onResolve == null
            ? null
            : () => widget.onResolve!(choice),
      ),
      onRetry: widget.onRetry,
      onReload: widget.onReload,
      onDone: widget.onDone,
      error: widget.error,
    );
  }
}
