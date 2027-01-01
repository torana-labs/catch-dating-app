import 'package:catch_host_app/live/assistance/event_assistance_delivery_copy.dart'
    show deliveryAttemptLabel;
import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart'
    show runtimeRouteLabel;
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_runtime_outcomes_section.dart'
    show rehearsalOutcomeLabel;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_view.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_outcome.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Sending one made-up guest's latest directions by hand: the host picks
/// what will happen to the message and sends it, then can record a later
/// report for any attempt. The rehearsal applies the live delivery rules,
/// so it can hold a send back; nothing reaches a real phone.
///
/// It reads only its arguments; the late joiner sheet runs both callbacks
/// through the assistance editor.
class HostRehearsalLateJoinMessageSection extends StatefulWidget {
  const HostRehearsalLateJoinMessageSection({
    super.key,
    required this.canSend,
    required this.attempts,
    required this.conflicting,
    required this.held,
    required this.busy,
    required this.onSend,
    required this.onReport,
  });

  /// Whether the directions are still waiting for the guest.
  final bool canSend;
  final List<RehearsalDeliveryAttempt> attempts;

  /// Whether the reports for these directions disagree.
  final bool conflicting;

  /// Whether the last send was held back by the delivery rules.
  final bool held;

  /// Another command is on its way or has no answer yet, so neither runs.
  final bool busy;
  final ValueChanged<RehearsalDeliveryOutcome>? onSend;
  final void Function(String attemptId, RehearsalConfirmedOutcome outcome)?
  onReport;

  @override
  State<HostRehearsalLateJoinMessageSection> createState() =>
      _HostRehearsalLateJoinMessageSectionState();
}

class _HostRehearsalLateJoinMessageSectionState
    extends State<HostRehearsalLateJoinMessageSection> {
  RehearsalDeliveryOutcome _outcome = rehearsalOutcomeChoices.first;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onSend = widget.onSend;
    final onReport = widget.onReport;
    final outcomes = {
      for (final o in rehearsalOutcomeChoices) rehearsalOutcomeKey(o): o,
    };
    // A report says what happened, so "unknown" is not one.
    final reports = {
      for (final o
          in rehearsalOutcomeChoices.whereType<RehearsalConfirmedOutcome>())
        rehearsalOutcomeKey(o): o,
    };
    return CatchSectionList(
      key: const ValueKey<String>('host-rehearsal-late-join-message'),
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.hostPracticeMessageTitle,
          footer: EventRehearsalSectionFooter(
            body: l10n.hostPracticeMessageBody,
            busy: widget.busy,
            commands: [
              if (widget.canSend)
                (
                  id: 'host-rehearsal-late-join-send',
                  label: l10n.hostPracticeMessageSend,
                  variant: CatchButtonVariant.secondary,
                  onPressed: onSend == null ? null : () => onSend(_outcome),
                ),
            ],
          ),
          children: [
            if (widget.canSend)
              CatchChoiceField<String>(
                key: const ValueKey<String>(
                  'host-rehearsal-late-join-send-outcome',
                ),
                label: l10n.hostPracticeMessageOutcome,
                value: rehearsalOutcomeKey(_outcome),
                options: [
                  for (final MapEntry(:key, :value) in outcomes.entries)
                    CatchSelectionMenuItem(
                      value: key,
                      label: rehearsalOutcomeLabel(l10n, value),
                    ),
                ],
                onChanged: (key) => setState(() => _outcome = outcomes[key]!),
              ),
          ],
        ),
        if (widget.held)
          CatchNotice.inline(
            key: const ValueKey<String>('host-rehearsal-late-join-held'),
            tone: CatchNoticeTone.warning,
            body: l10n.hostPracticeMessageHeld,
          ),
        if (widget.conflicting)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l10n.eventAssistanceDeliveryStatusConflictingEvidence,
          ),
        if (widget.attempts.isNotEmpty)
          CatchSection(
            children: [
              for (final (index, attempt) in widget.attempts.indexed)
                CatchChoiceField<String>(
                  key: ValueKey<String>(
                    'host-rehearsal-late-join-report-${attempt.attemptId}',
                  ),
                  label: [
                    l10n.hostEventRehearsalUpdatesAttempt(number: index + 1),
                    runtimeRouteLabel(l10n, attempt.route),
                  ].join(' · '),
                  value: null,
                  placeholder: deliveryAttemptLabel(
                    l10n,
                    AssistanceDeliveryAttemptState.values.byName(
                      attempt.status.name,
                    ),
                  ),
                  help: l10n.hostPracticeMessageReport,
                  options: [
                    for (final MapEntry(:key, :value) in reports.entries)
                      CatchSelectionMenuItem(
                        value: key,
                        label: rehearsalOutcomeLabel(l10n, value),
                      ),
                  ],
                  onChanged: (key) {
                    if (!widget.busy) {
                      onReport?.call(attempt.attemptId, reports[key]!);
                    }
                  },
                ),
            ],
          ),
      ],
    );
  }
}
