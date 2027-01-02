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
/// what will happen to the message and sends it. The rehearsal applies the live delivery rules,
/// so it can hold a send back; nothing reaches a real phone.
///
/// It reads only its arguments; the late joiner sheet runs both callbacks
/// through the assistance editor.
class HostRehearsalLateJoinMessageSection extends StatefulWidget {
  const HostRehearsalLateJoinMessageSection({
    super.key,
    required this.canSend,
    required this.busy,
    required this.onSend,
  });

  /// Whether the directions are still waiting for the guest.
  final bool canSend;

  /// Another command is on its way or has no answer yet, so neither runs.
  final bool busy;
  final ValueChanged<RehearsalDeliveryOutcome>? onSend;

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
    final outcomes = {
      for (final o in rehearsalOutcomeChoices) rehearsalOutcomeKey(o): o,
    };
    return CatchSection(
      key: const ValueKey<String>('host-rehearsal-late-join-message'),
      title: l10n.hostPracticeMessageTitle,
      footer: EventRehearsalCommandsBody(
        body: l10n.hostPracticeMessageBody,
        busy: widget.busy,
        commands: [
          if (widget.canSend)
            (
              id: 'host-rehearsal-late-join-send',
              label: l10n.hostPracticeMessageSend,
              emphasis: CatchDockActionEmphasis.quiet,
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
    );
  }
}

/// A later report for each attempt to send the directions.
class HostRehearsalLateJoinReportsSection extends StatelessWidget {
  const HostRehearsalLateJoinReportsSection({
    super.key,
    required this.attempts,
    required this.busy,
    required this.onReport,
  });

  final List<RehearsalDeliveryAttempt> attempts;

  /// Another command is on its way or has no answer yet, so none is recorded.
  final bool busy;
  final void Function(String attemptId, RehearsalConfirmedOutcome outcome)?
  onReport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A report says what happened, so "unknown" is not one.
    final reports = {
      for (final o
          in rehearsalOutcomeChoices.whereType<RehearsalConfirmedOutcome>())
        rehearsalOutcomeKey(o): o,
    };
    return CatchSection(
      children: [
        for (final (index, attempt) in attempts.indexed)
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
              AssistanceDeliveryAttemptState.values.byName(attempt.status.name),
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
              if (!busy) {
                onReport?.call(attempt.attemptId, reports[key]!);
              }
            },
          ),
      ],
    );
  }
}
