import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The Sends history in order: Choose what to send and WhatsApp Business
/// settings, the handoffs that need the host's own send, then every
/// campaign, announcement and follower update, newest first.
class HostSendsBody extends StatelessWidget {
  const HostSendsBody({
    super.key,
    required this.state,
    required this.onChoose,
    required this.onSettings,
    required this.onOpen,
    required this.onLoadMore,
    required this.onOpenTask,
    required this.onReplan,
    required this.onLoadMoreTasks,
    required this.onRetry,
    this.busy = false,
    this.replanning = false,
  });

  final HostSendsState state;
  final VoidCallback onChoose;
  final VoidCallback onSettings;
  final ValueChanged<HostSendSummary> onOpen;
  final VoidCallback onLoadMore;
  final ValueChanged<HostManualSendTask> onOpenTask;
  final ValueChanged<List<HostManualSendTask>> onReplan;
  final VoidCallback onLoadMoreTasks;
  final VoidCallback onRetry;

  /// A campaign is opening or a command is running.
  final bool busy;

  /// The handoff route check is running.
  final bool replanning;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final history = state.history;
    final rows = switch (history?.items) {
      final items? => CatchFilled.of([
        for (final send in items)
          CatchIndexRow(
            key: ValueKey<String>('host-send-${hostSendKey(send)}'),
            title: hostSendTitle(l10n, send),
            subtitle: hostSendMetadata(l10n, send),
            // Stacked under the details, never beside them.
            meta: hostSendStatus(l10n, send),
            metaTone: hostSendStatusTone(send),
            icon: CatchIcons.send,
            end: const CatchRowEnd.opens(),
            onTap: busy ? null : () => onOpen(send),
          ),
      ]),
      null => null,
    };
    final Widget? message = switch (state.historyStatus) {
      HostSendsReadStatus.loading => null,
      HostSendsReadStatus.error => CatchLocalizedErrorState(
        state.historyError ?? StateError('Sent messages could not be read'),
        title: l10n.loadFailedSentMessages,
        context: AppErrorContext.chat,
        onRetry: onRetry,
      ),
      HostSendsReadStatus.ready when state.nothingSent =>
        CatchEmptyState.because(
          CatchEmptyReason.firstUse(
            title: l10n.emptySentTitle,
            message: l10n.emptySentBody,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-sends-new-message'),
              label: l10n.hostInboxNewMessage,
              onPressed: onChoose,
            ),
          ),
          key: const ValueKey<String>('host-sends-empty'),
          icon: CatchIcons.send,
        ),
      HostSendsReadStatus.ready => null,
    };
    final commands = CatchFilled.of([
      // The empty message offers it.
      if (!state.nothingSent)
        CatchButton(
          key: const ValueKey<String>('host-sends-new-message'),
          label: l10n.hostSendsChooseIntent,
          leading: CatchIcon(CatchIcons.add, size: CatchIconSize.md),
          onPressed: busy ? null : onChoose,
        ),
      if (state.showWhatsappSetup)
        CatchButton(
          key: const ValueKey<String>('host-sends-settings'),
          label: l10n.hostSendsSettings,
          variant: CatchButtonVariant.secondary,
          onPressed: busy ? null : onSettings,
        ),
    ]);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: message,
      children: [
        if (commands != null)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [...commands],
          ),
        if (state.showQueue)
          HostSendsQueueSection(
            state: state,
            replanning: replanning,
            onOpenTask: onOpenTask,
            onReplan: onReplan,
            onLoadMore: onLoadMoreTasks,
            onRetry: onRetry,
          ),
        if (state.historyStatus == HostSendsReadStatus.loading)
          const CatchSkeleton.page(CatchSkeletonBlock.rows),
        if (rows != null) ...[
          CatchSection(
            title: l10n.hostMessagingWorkspaceSends,
            children: [...rows],
          ),
          if (history?.nextPageError != null)
            CatchSection.failed(
              message: l10n.loadFailedMoreMessages,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onLoadMore,
            )
          else if (history?.hasMore ?? false)
            CatchButton(
              key: const ValueKey<String>('host-sends-more'),
              label: l10n.hostSendsLoadMore,
              variant: CatchButtonVariant.secondary,
              status: history!.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: history.loadingMore ? null : onLoadMore,
            ),
        ],
      ],
    );
  }
}

/// The personal WhatsApp handoffs still to send by hand: each person, where
/// the handoff is, Check options, what Catch keeps, and Load more. Hidden
/// when there is nothing to send.
class HostSendsQueueSection extends StatelessWidget {
  const HostSendsQueueSection({
    super.key,
    required this.state,
    required this.onOpenTask,
    required this.onReplan,
    required this.onLoadMore,
    required this.onRetry,
    this.replanning = false,
    this.explained = true,
  });

  final HostSendsState state;
  final ValueChanged<HostManualSendTask> onOpenTask;
  final ValueChanged<List<HostManualSendTask>> onReplan;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
  final bool replanning;

  /// Says under the list how long a draft is kept and that only the host
  /// sends it. New message leaves that to the list of sends.
  final bool explained;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.tasksStatus) {
      case HostSendsReadStatus.loading:
        return CatchSection.loading(
          key: const ValueKey<String>('host-manual-send-queue-loading'),
          title: l10n.hostManualSendQueueTitle,
          rows: 1,
        );
      case HostSendsReadStatus.error:
        return CatchSection.failed(
          key: const ValueKey<String>('host-manual-send-queue-error'),
          title: l10n.hostManualSendQueueTitle,
          message: l10n.loadFailedMessagesToSend,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: onRetry,
        );
      case HostSendsReadStatus.ready:
        break;
    }
    final tasks = state.activeTasks;
    final rows = CatchFilled.of([
      for (final task in tasks)
        CatchIndexRow(
          key: ValueKey<String>('host-manual-send-${task.taskId}'),
          title: task.displayName,
          subtitle: hostManualTaskBody(l10n, task),
          // Stacked under the details, never beside them.
          meta: hostManualTaskStatus(l10n, task),
          end: const CatchRowEnd.opens(),
          onTap: () => onOpenTask(task),
        ),
    ]);
    if (rows == null) return const SizedBox.shrink();
    final pages = state.tasks!;
    return CatchStack(
      key: const ValueKey<String>('host-manual-send-queue'),
      gap: CatchStackGap.g8,
      children: [
        CatchSection(
          title: l10n.hostManualSendQueueTitle,
          note: l10n.hostSendsRecipients(count: tasks.length),
          action: CatchSectionAction(
            label: l10n.hostManualSendQueueReplan,
            onPressed: replanning ? null : () => onReplan(tasks),
          ),
          children: [...rows],
        ),
        if (explained)
          CatchText(
            l10n.hostManualSendQueueDisclosure,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (pages.nextPageError != null)
          CatchSection.failed(
            message: l10n.loadFailedMoreMessages,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onLoadMore,
          )
        else if (pages.hasMore)
          CatchButton(
            label: l10n.hostSendsLoadMore,
            variant: CatchButtonVariant.secondary,
            status: pages.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: pages.loadingMore ? null : onLoadMore,
          ),
      ],
    );
  }
}

/// A send's stable key.
String hostSendKey(HostSendSummary send) => switch (send) {
  HostCampaignSendSummary(:final campaignId) => 'campaign-$campaignId',
  HostAnnouncementSendSummary(:final broadcastId) =>
    'announcement-$broadcastId',
  HostFollowerUpdateSendSummary(:final postId) => 'update-$postId',
};

/// A send's title: the campaign, the event, or Follower update.
String hostSendTitle(AppLocalizations l10n, HostSendSummary send) =>
    switch (send) {
      HostCampaignSendSummary campaign => campaign.name,
      HostAnnouncementSendSummary announcement => announcement.eventName,
      HostFollowerUpdateSendSummary() => l10n.hostSendsFollowerUpdateChannel,
    };

/// The channel, the audience or template, and the date.
String hostSendMetadata(AppLocalizations l10n, HostSendSummary send) =>
    switch (send) {
      HostCampaignSendSummary campaign => [
        l10n.hostSendsWhatsappBusinessChannel,
        campaign.templateName ?? campaign.templateId,
        AppTimeFormatters.shortDate(campaign.activityAt),
      ].join(' · '),
      HostAnnouncementSendSummary announcement => [
        l10n.hostSendsCatchAnnouncementChannel,
        l10n.hostSendsRecipients(count: announcement.recipientCount),
        AppTimeFormatters.shortDate(announcement.sentAt),
      ].join(' · '),
      HostFollowerUpdateSendSummary update => [
        l10n.hostSendsFollowersAudience,
        if (update.hasTrackedDelivery)
          l10n.hostSendsRecipients(count: update.activityAvailableCount),
        AppTimeFormatters.shortDate(update.createdAt),
      ].join(' · '),
    };

/// A send's status tone: a warning when delivery needs attention.
CatchIndexRowTone hostSendStatusTone(HostSendSummary send) => switch (send) {
  HostAnnouncementSendSummary(:final partialFailure) when partialFailure =>
    CatchIndexRowTone.warning,
  HostFollowerUpdateSendSummary update
      when update.hasTrackedDelivery && !update.deliveryCompleted =>
    CatchIndexRowTone.warning,
  _ => CatchIndexRowTone.neutral,
};

/// The campaign's status, the announcement's audience or partial
/// delivery, or the follower update's delivery.
String hostSendStatus(AppLocalizations l10n, HostSendSummary send) =>
    switch (send) {
      HostCampaignSendSummary campaign => campaign.status,
      HostAnnouncementSendSummary announcement =>
        announcement.partialFailure
            ? l10n.hostSendsPartial
            : announcement.audience,
      HostFollowerUpdateSendSummary update =>
        l10n.hostSendsFollowerDeliveryStatus(status: update.deliveryStatus),
    };

/// Where a handoff is: queued, or opened in WhatsApp.
String hostManualTaskBody(AppLocalizations l10n, HostManualSendTask task) =>
    task.status == HostManualSendTaskStatus.handoffOpened
    ? l10n.hostManualSendTaskOpenedBody
    : l10n.hostManualSendTaskQueuedBody;

/// A handoff's status label.
String hostManualTaskStatus(AppLocalizations l10n, HostManualSendTask task) =>
    switch (task.status) {
      HostManualSendTaskStatus.queued => l10n.hostManualSendTaskQueued,
      HostManualSendTaskStatus.handoffOpened => l10n.hostManualSendTaskOpened,
      HostManualSendTaskStatus.hostMarkedSent =>
        l10n.hostManualSendTaskHostMarkedSent,
      HostManualSendTaskStatus.skipped => l10n.hostManualSendTaskSkipped,
      HostManualSendTaskStatus.cancelled => l10n.hostManualSendTaskCancelled,
      HostManualSendTaskStatus.superseded => l10n.hostManualSendTaskSuperseded,
      HostManualSendTaskStatus.expired => l10n.hostManualSendTaskExpired,
    };
