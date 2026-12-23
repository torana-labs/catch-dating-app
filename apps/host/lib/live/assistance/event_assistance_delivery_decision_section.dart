import 'package:catch_host_app/live/assistance/event_assistance_delivery_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum EventAssistanceDeliveryPhase {
  ready,
  submitting,
  retryRequired,
  refreshRequired,
  saved,
  readOnly,
}

/// Evidence, scheduled work and manual ownership remain independent facts.
class EventAssistanceDeliveryDecisionSection extends StatelessWidget {
  const EventAssistanceDeliveryDecisionSection({
    super.key,
    required this.item,
    required this.actorUid,
    required this.phase,
    required this.onRetry,
    required this.onReload,
    required this.onDone,
    this.onTakeOver,
    this.error,
    this.contextMessage,
    this.practice = false,
  });
  final AssistanceDeliveryEvidence item;
  final String actorUid;
  final EventAssistanceDeliveryPhase phase;
  final VoidCallback? onTakeOver;
  final VoidCallback onRetry, onReload, onDone;
  final Object? error;
  final String? contextMessage;
  final bool practice;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = phase == EventAssistanceDeliveryPhase.submitting;
    return CatchStack(
      gap: CatchStackGap.g20,
      children: [
        CatchStack(
          gap: CatchStackGap.g6,
          children: [
            CatchText(
              item.displayName ?? l10n.eventAssistanceDeliveryUnknownGuest,
              variant: CatchTextVariant.titleBar,
            ),
            CatchText(
              deliveryPurposeLabel(l10n, item.purpose),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            CatchText(
              deliveryTimeLabel(context, item.createdAt),
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
            if (item.lifecycle != AssistanceMessageLifecycle.active)
              CatchText(
                switch (item.lifecycle) {
                  AssistanceMessageLifecycle.cancelled =>
                    l10n.eventAssistanceDeliveryStopReasonCancelled,
                  AssistanceMessageLifecycle.superseded =>
                    l10n.eventAssistanceDeliveryStopReasonSuperseded,
                  AssistanceMessageLifecycle.responded =>
                    l10n.eventAssistanceDeliveryStopReasonResponded,
                  AssistanceMessageLifecycle.active => '',
                },
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            if (contextMessage != null)
              CatchText(
                contextMessage!,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        if (item.attendeeId == null)
          CatchNotice.inline(
            tone: CatchNoticeTone.neutral,
            body: l10n.eventAssistanceDeliverySourceChanged,
          ),
        CatchSection(
          title: l10n.eventAssistanceDeliveryEvidence,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchStack(
              gap: CatchStackGap.g4,
              children: [
                CatchText(
                  deliveryStatusLabel(l10n, item.status),
                  variant: CatchTextVariant.titleRow,
                ),
                if (item.status == AssistanceDeliveryStatus.accepted)
                  CatchText(
                    l10n.eventAssistanceDeliveryAcceptedBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                if (item.status == AssistanceDeliveryStatus.unknown ||
                    item.status == AssistanceDeliveryStatus.conflictingEvidence)
                  CatchText(
                    l10n.eventAssistanceDeliveryUnknownBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                if (item.status == AssistanceDeliveryStatus.revoked)
                  CatchText(
                    l10n.eventAssistanceDeliveryRevokedBody,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
              ],
            ),
          ],
        ),
        CatchSection(
          title: l10n.eventAssistanceDeliveryCoordination,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchText(
              item.handling is AssistanceManualDeliveryHandling
                  ? l10n.eventAssistanceDeliveryManualStopped
                  : practice && item.coordination is AssistanceDeliveryUntracked
                  ? l10n.eventAssistanceDeliveryPracticeSending
                  : deliveryCoordinationLabel(l10n, item.coordination),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        CatchSection(
          title: l10n.eventAssistanceDeliveryHandling,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchText(
              deliveryHandlingLabel(l10n, item.handling, actorUid),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        if (item.attempts.isNotEmpty)
          CatchSection(
            title: l10n.eventAssistanceDeliveryAttempts,
            children: [
              for (final (i, attempt) in item.attempts.indexed)
                CatchIndexRow(
                  key: ValueKey('delivery.attempt.$i'),
                  icon: CatchIcons.chat,
                  title: switch (attempt.channel) {
                    AssistanceDeliveryChannel.sms =>
                      l10n.eventAssistanceRuntimeSms,
                    AssistanceDeliveryChannel.whatsapp =>
                      l10n.eventAssistanceRuntimeWhatsapp,
                    AssistanceDeliveryChannel.rcs =>
                      l10n.eventAssistanceRuntimeRcs,
                  },
                  subtitle: deliveryAttemptLabel(l10n, attempt.state),
                  meta: deliveryTimeLabel(context, attempt.at),
                  density: CatchIndexRowSize.regular,
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
        if (error != null) CatchLocalizedErrorBanner(error!),
        if (phase == EventAssistanceDeliveryPhase.ready &&
            item.offersManualHandoff)
          CatchStack(
            children: [
              CatchText(
                l10n.eventAssistanceDeliveryTakeOverBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              CatchButton(
                key: const ValueKey('delivery.takeOver'),
                label: l10n.eventAssistanceDeliveryTakeOver,
                fullWidth: true,
                onPressed: onTakeOver,
              ),
            ],
          ),
        if (busy)
          CatchButton(
            label: l10n.eventAssistanceDeliveryTakeOver,
            status: CatchButtonStatus.loading,
            fullWidth: true,
            onPressed: null,
          ),
        if (phase == EventAssistanceDeliveryPhase.retryRequired)
          CatchStack(
            children: [
              CatchNotice.inline(
                tone: CatchNoticeTone.warning,
                body: l10n.eventAssistanceDeliveryRetryBody,
              ),
              CatchButton(
                label: l10n.eventAssistanceDeliveryRetry,
                fullWidth: true,
                onPressed: onRetry,
              ),
            ],
          ),
        if (phase == EventAssistanceDeliveryPhase.refreshRequired)
          CatchStack(
            children: [
              CatchNotice.inline(
                tone: CatchNoticeTone.warning,
                body: l10n.eventAssistanceDeliveryRefresh,
              ),
              CatchButton(
                label: l10n.eventAssistanceDeliveryReload,
                fullWidth: true,
                onPressed: onReload,
              ),
            ],
          ),
        if (phase == EventAssistanceDeliveryPhase.saved)
          CatchNotice.inline(
            tone: CatchNoticeTone.success,
            title: l10n.eventAssistanceDeliverySaved,
            body: l10n.eventAssistanceDeliverySavedBody,
          ),
        CatchButton(
          label: l10n.eventAssistanceDeliveryDone,
          variant: CatchButtonVariant.secondary,
          fullWidth: true,
          onPressed: busy ? null : onDone,
        ),
      ],
    );
  }
}
