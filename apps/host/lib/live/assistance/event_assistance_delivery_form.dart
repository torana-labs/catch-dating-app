import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One message to a guest: whether it arrived, what happens next, who talks to
/// them, and the button that says "I will".
class EventAssistanceDeliveryForm extends StatelessWidget {
  const EventAssistanceDeliveryForm({
    super.key,
    required this.item,
    required this.actorUid,
    required this.phase,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.onTakeOver,
    this.readOnly,
    this.error,
    this.practice = false,
  });
  final AssistanceDeliveryEvidence item;
  final String actorUid;
  final EventAssistancePhase phase;
  final VoidCallback? onTakeOver;
  final VoidCallback onRetry, onReload, onDone;

  /// Why this host can't take the message over.
  final String? readOnly;
  final Object? error;
  final bool practice;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final offers = item.offersManualHandoff && onTakeOver != null;
    final ended = switch (item.lifecycle) {
      AssistanceMessageLifecycle.cancelled =>
        l10n.eventAssistanceDeliveryStopReasonCancelled,
      AssistanceMessageLifecycle.superseded =>
        l10n.eventAssistanceDeliveryStopReasonSuperseded,
      AssistanceMessageLifecycle.responded =>
        l10n.eventAssistanceDeliveryStopReasonResponded,
      AssistanceMessageLifecycle.active => null,
    };
    return EventAssistanceDecisionSheet(
      [
        if (ended != null)
          CatchText(
            ended,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        CatchSection(
          children: [
            CatchFactRow(
              label: l10n.eventAssistanceDeliveryEvidence,
              value: deliveryEvidenceLabel(l10n, item.status),
            ),
            CatchFactRow(
              label: l10n.eventAssistanceDeliveryCoordination,
              value: item.handling is AssistanceManualDeliveryHandling
                  ? l10n.eventAssistanceDeliveryManualStopped
                  : practice && item.coordination is AssistanceDeliveryUntracked
                  ? l10n.eventAssistanceDeliveryPracticeSending
                  : deliveryCoordinationLabel(l10n, item.coordination),
            ),
            CatchFactRow(
              label: l10n.eventAssistanceDeliveryHandling,
              value: deliveryHandlingLabel(l10n, item.handling, actorUid),
            ),
          ],
        ),
        if (item.attempts.isNotEmpty)
          CatchSection(
            title: l10n.eventAssistanceDeliveryAttempts,
            children: [
              for (final (i, attempt) in item.attempts.indexed)
                CatchFactRow(
                  key: ValueKey('delivery.attempt.$i'),
                  label: switch (attempt.channel) {
                    AssistanceDeliveryChannel.sms =>
                      l10n.eventAssistanceRuntimeSms,
                    AssistanceDeliveryChannel.whatsapp =>
                      l10n.eventAssistanceRuntimeWhatsapp,
                    AssistanceDeliveryChannel.rcs =>
                      l10n.eventAssistanceRuntimeRcs,
                  },
                  value:
                      '${deliveryAttemptLabel(l10n, attempt.state)}\n'
                      '${deliveryTimeLabel(attempt.at)}',
                ),
            ],
          ),
        if (offers && phase == EventAssistancePhase.ready)
          CatchText(
            l10n.eventAssistanceDeliveryTakeOverBody,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
      title: item.displayName ?? l10n.eventAssistanceDeliveryUnknownGuest,
      subtitle:
          '${deliveryPurposeLabel(l10n, item.purpose)} · '
          '${deliveryTimeLabel(item.createdAt)}',
      phase: phase,
      readOnly: item.attendeeId == null
          ? l10n.eventAssistanceDeliverySourceChanged
          : readOnly,
      save: offers
          ? CatchDockAction(
              key: const ValueKey('delivery.takeOver'),
              label: l10n.eventAssistanceDeliveryTakeOver,
              onPressed: onTakeOver,
            )
          : null,
      onRetry: onRetry,
      onReload: onReload,
      onDone: onDone,
      error: error,
      retryLabel: l10n.eventAssistanceDeliveryRetry,
      unconfirmed: l10n.eventAssistanceDeliveryRetryBody,
      changed: l10n.eventAssistanceDeliveryRefresh,
      saved: l10n.eventAssistanceDeliverySavedBody,
    );
  }
}
