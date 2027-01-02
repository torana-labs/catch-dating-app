import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_campaign_policy.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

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

/// What a host can do with a saved campaign.
enum HostCampaignAction { approve, send, refresh, cancel, newCampaign }

/// A campaign's report: its status and audience counts, what blocks it,
/// how delivery went, and Approve, Send now, Refresh, Cancel and New
/// campaign.
class HostSendsCampaignSection extends StatelessWidget {
  const HostSendsCampaignSection({
    super.key,
    required this.campaign,
    required this.onAction,
    this.running,
    this.error,
    this.canCancel = false,
  });

  final HostCampaign campaign;
  final ValueChanged<HostCampaignAction> onAction;

  /// The action on its way; no other starts until it ends.
  final HostCampaignAction? running;

  /// Why the last action did not go through.
  final Object? error;
  final bool canCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final counts = campaign.audienceCounts;
    final delivery = campaign.deliveryCounts;
    final number = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    ).format;
    return CatchStack(
      key: ValueKey<String>('host-campaign-report-${campaign.campaignId}'),
      children: [
        if (campaign.blockers.isNotEmpty)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: [
              for (final blocker in campaign.blockers)
                hostCampaignBlockerLabel(l10n, blocker),
            ].join('\n'),
          ),
        CatchSection(
          title: l10n.hostSendsCampaignStatus(status: campaign.status),
          children: [
            for (final (label, value) in [
              (
                l10n.hostSendsReachable,
                l10n.hostSendsReachableCount(
                  reachable: number(counts['reachable']),
                  total: number(counts['total']),
                ),
              ),
              (l10n.hostSendsOptedOut, number(counts['optedOut'])),
              (l10n.hostSendsUnknownPermission, number(counts['unknown'])),
              if (delivery.values.values.any((value) => value > 0)) ...[
                (l10n.hostPeopleSendSent, number(delivery['sent'])),
                (l10n.hostPeopleSendDelivered, number(delivery['delivered'])),
                (l10n.hostPeopleSendRead, number(delivery['read'])),
                (l10n.hostSendsNotArrived, number(delivery['failed'])),
              ],
            ])
              CatchFactRow(label: label, value: value),
          ],
        ),
        if (error case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.organizer),
        CatchStack(
          direction: CatchStackDirection.row,
          wrap: true,
          children: [
            for (final (action, label, variant) in [
              if (campaign.canApprove)
                (
                  HostCampaignAction.approve,
                  l10n.hostsHostAudienceApprove,
                  CatchButtonVariant.primary,
                ),
              if (campaign.canDispatch)
                (
                  HostCampaignAction.send,
                  l10n.hostsHostAudienceSendNow,
                  CatchButtonVariant.primary,
                ),
              (
                HostCampaignAction.refresh,
                l10n.hostsHostAudienceRefresh,
                CatchButtonVariant.secondary,
              ),
              if (canCancel)
                (
                  HostCampaignAction.cancel,
                  l10n.hostsHostAudienceCancel,
                  CatchButtonVariant.quiet,
                ),
              (
                HostCampaignAction.newCampaign,
                l10n.hostsHostAudienceNewCampaign,
                CatchButtonVariant.quiet,
              ),
            ])
              CatchButton(
                key: ValueKey<String>('host-campaign-${action.name}'),
                label: label,
                variant: variant,
                status: action == running
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: () {
                  if (running == null) onAction(action);
                },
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
