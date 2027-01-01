import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_campaign_policy.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A sent announcement or follower update: who it reached, when, and how
/// delivery went.
class HostSendsReportBody extends StatelessWidget {
  const HostSendsReportBody({super.key, required this.send});

  final HostSendSummary send;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final send = this.send;
    return switch (send) {
      HostAnnouncementSendSummary announcement => CatchNotice.inline(
        key: const ValueKey<String>('host-send-report-announcement'),
        tone: announcement.partialFailure
            ? CatchNoticeTone.warning
            : CatchNoticeTone.status,
        title: announcement.eventName,
        body: [
          l10n.hostSendsRecipients(count: announcement.recipientCount),
          AppTimeFormatters.dateTime(announcement.sentAt),
          if (announcement.partialFailure) l10n.hostSendsPartial,
        ].join(' · '),
      ),
      HostFollowerUpdateSendSummary update => CatchNotice.inline(
        key: const ValueKey<String>('host-send-report-follower-update'),
        tone: update.deliveryCompleted
            ? CatchNoticeTone.status
            : CatchNoticeTone.warning,
        title: l10n.hostSendsFollowersAudience,
        body: [
          AppTimeFormatters.dateTime(update.createdAt),
          if (update.eventId != null) l10n.hostSendsLinkedEventUpdate,
          l10n.hostSendsFollowerDeliveryStatus(status: update.deliveryStatus),
          if (update.hasTrackedDelivery)
            l10n.hostSendsRecipients(count: update.activityAvailableCount),
          if (update.whatsapp case final whatsapp?)
            l10n.hostSendsFollowerUpdateWhatsapp(
              sent: whatsapp.sentCount,
              delivered: whatsapp.deliveredCount,
              skipped: whatsapp.skippedCount,
            ),
        ].join(' · '),
      ),
      HostCampaignSendSummary() => const SizedBox.shrink(),
    };
  }
}

/// A campaign's report: its status and audience counts, what blocks it,
/// how delivery went, and Approve, Send now, Refresh, Cancel and New
/// campaign.
class HostSendsCampaignSection extends StatelessWidget {
  const HostSendsCampaignSection({
    super.key,
    required this.campaign,
    required this.onRefresh,
    required this.onNew,
    this.onApprove,
    this.onSend,
    this.onCancel,
    this.busy = false,
  });

  final HostCampaign campaign;
  final VoidCallback? onApprove;
  final VoidCallback? onSend;
  final VoidCallback? onCancel;
  final VoidCallback onRefresh;
  final VoidCallback onNew;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final counts = campaign.audienceCounts;
    final delivery = campaign.deliveryCounts;
    final status = busy ? CatchButtonStatus.loading : CatchButtonStatus.idle;
    return CatchStack(
      key: ValueKey<String>('host-campaign-report-${campaign.campaignId}'),
      children: [
        CatchNotice.inline(
          tone: campaign.blockers.isEmpty
              ? CatchNoticeTone.status
              : CatchNoticeTone.warning,
          title: l10n.hostsHostAudienceCampaignStatus(
            status: l10n.hostSendsCampaignStatus(status: campaign.status),
          ),
          body: l10n.hostsHostAudienceCampaignCounts(
            total: counts['total'],
            reachable: counts['reachable'],
            optedOut: counts['optedOut'],
            unknown: counts['unknown'],
          ),
        ),
        if (campaign.blockers.isNotEmpty)
          CatchText(
            campaign.blockers
                .map((value) => hostCampaignBlockerLabel(l10n, value))
                .join(' · '),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.warning,
          ),
        if (delivery.values.values.any((value) => value > 0))
          CatchText(
            l10n.hostsHostAudienceDeliveryCounts(
              sent: delivery['sent'],
              delivered: delivery['delivered'],
              read: delivery['read'],
              failed: delivery['failed'],
            ),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
            if (onApprove != null)
              CatchButton(
                key: const ValueKey<String>('host-campaign-approve'),
                label: l10n.hostsHostAudienceApprove,
                status: status,
                onPressed: busy ? null : onApprove,
              ),
            if (onSend != null)
              CatchButton(
                key: const ValueKey<String>('host-campaign-send'),
                label: l10n.hostsHostAudienceSendNow,
                status: status,
                onPressed: busy ? null : onSend,
              ),
            CatchButton(
              key: const ValueKey<String>('host-campaign-refresh'),
              label: l10n.hostsHostAudienceRefresh,
              variant: CatchButtonVariant.secondary,
              onPressed: busy ? null : onRefresh,
            ),
            if (onCancel != null)
              CatchButton(
                key: const ValueKey<String>('host-campaign-cancel'),
                label: l10n.hostsHostAudienceCancel,
                variant: CatchButtonVariant.quiet,
                onPressed: busy ? null : onCancel,
              ),
            CatchButton(
              key: const ValueKey<String>('host-campaign-new'),
              label: l10n.hostsHostAudienceNewCampaign,
              variant: CatchButtonVariant.quiet,
              onPressed: busy ? null : onNew,
            ),
          ],
        ),
      ],
    );
  }
}

/// A campaign blocker in the host's words.
String hostCampaignBlockerLabel(
  AppLocalizations l10n,
  String value,
) => switch (value) {
  HostCampaignBlockers.providerSetupRequired =>
    l10n.hostsHostAudienceBlockerProvider,
  HostCampaignBlockers.senderInactive => l10n.hostsHostAudienceBlockerSender,
  HostCampaignBlockers.templateMissing ||
  HostCampaignBlockers.templateUnapproved =>
    l10n.hostsHostAudienceBlockerTemplate,
  HostCampaignBlockers.noReachableRecipients =>
    l10n.hostsHostAudienceBlockerNoRecipients,
  HostCampaignBlockers.audienceCoveragePartial =>
    l10n.hostsHostAudienceBlockerCoverage,
  HostCampaignBlockers.audienceTooLarge =>
    l10n.hostsHostAudienceBlockerTooLarge,
  HostCampaignBlockers.eventMissing ||
  HostCampaignBlockers.eventUnavailable => l10n.hostsHostAudienceBlockerEvent,
  HostCampaignBlockers.scheduleInPast => l10n.hostsHostAudienceBlockerSchedule,
  _ => value,
};
