import 'package:catch_host_app/live/assistance/event_assistance_delivery_copy.dart'
    show deliveryAttemptLabel;
import 'package:catch_host_app/live/assistance/event_assistance_runtime_copy.dart'
    show runtimeRouteLabel;
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_runtime_preview_section.dart'
    show rehearsalOutcomeLabel;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_view.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_outcome.dart';
import 'package:catch_live/domain/event_rehearsal_runtime_draft.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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

  /// Both null while another command is on its way or unresolved.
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
    final copy = catchFieldCopy(l10n);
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
    return CatchStack(
      key: const ValueKey<String>('host-rehearsal-late-join-message'),
      gap: CatchStackGap.g8,
      children: [
        CatchText(
          l10n.hostPracticeMessageTitle,
          variant: CatchTextVariant.sectionTitle,
        ),
        CatchText(
          l10n.hostPracticeMessageBody,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        if (CatchFilled.of(widget.attempts) case final attempts?)
          CatchSection(
            children: [
              for (final (index, attempt) in attempts.indexed)
                CatchField<String>.select(
                  key: ValueKey<String>(
                    'host-rehearsal-late-join-report-${attempt.attemptId}',
                  ),
                  copy: copy,
                  title: [
                    l10n.hostEventRehearsalUpdatesAttempt(number: index + 1),
                    runtimeRouteLabel(l10n, attempt.route),
                  ].join(' · '),
                  contractExemption:
                      'Closed synthetic receipt union for one practice attempt.',
                  values: reports.keys.toList(),
                  hintText: deliveryAttemptLabel(
                    l10n,
                    AssistanceDeliveryAttemptState.values.byName(
                      attempt.status.name,
                    ),
                  ),
                  helperText: l10n.hostPracticeMessageReport,
                  itemLabelBuilder: (key) =>
                      rehearsalOutcomeLabel(l10n, reports[key]!),
                  onChanged: onReport == null
                      ? null
                      : (key) {
                          if (key != null) {
                            onReport(attempt.attemptId, reports[key]!);
                          }
                        },
                ),
            ],
          ),
        if (widget.conflicting)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l10n.eventAssistanceDeliveryStatusConflictingEvidence,
          ),
        if (widget.held)
          CatchNotice.inline(
            key: const ValueKey<String>('host-rehearsal-late-join-held'),
            tone: CatchNoticeTone.warning,
            body: l10n.hostPracticeMessageHeld,
          ),
        if (widget.canSend) ...[
          CatchSection(
            children: [
              CatchField<String>.select(
                key: const ValueKey<String>(
                  'host-rehearsal-late-join-send-outcome',
                ),
                copy: copy,
                title: l10n.hostPracticeMessageOutcome,
                contractExemption:
                    'Closed synthetic receipt union for one practice send.',
                values: outcomes.keys.toList(),
                value: rehearsalOutcomeKey(_outcome),
                itemLabelBuilder: (key) =>
                    rehearsalOutcomeLabel(l10n, outcomes[key]!),
                onChanged: onSend == null
                    ? null
                    : (key) {
                        if (key != null) {
                          setState(() => _outcome = outcomes[key]!);
                        }
                      },
              ),
            ],
          ),
          CatchButton(
            key: const ValueKey<String>('host-rehearsal-late-join-send'),
            label: l10n.hostPracticeMessageSend,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onSend == null ? null : () => onSend(_outcome),
          ),
        ],
      ],
    );
  }
}
