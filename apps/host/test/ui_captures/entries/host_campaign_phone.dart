// Marketing capture `host_campaign_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/people/people_captures.dart';

const _name = 'Trivia night: the next one';
final hostCampaignSentAt = DateTime(2026, 10, 24, 18);
const _audience = HostCampaignCounts({
  'total': 240,
  'reachable': 212,
  'optedOut': 9,
  'unknown': 19,
});
const _delivery = HostCampaignCounts({
  'sent': 212,
  'delivered': 204,
  'read': 161,
  'failed': 8,
});

/// A WhatsApp campaign's report, opened from Sends: who it could reach, then
/// sent, delivered, read and failed.
final hostCampaignPhoneCapture = ScreenCaptureEntry(
  id: 'host_campaign_phone',
  routeIds: const <String>['hostInboxScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostAudience.sends.campaignReport'],
  disableAnimations: true,
  providerOverrides: [
    ...hostPeopleCaptureOverrides(sends: hostCampaignSends),
    hostAudienceControllerProvider.overrideWithValue(_Reports()),
  ],
  drive: (tester) async {
    await tester.tap(find.text(_name));
    await pumpFeatureUi(tester);
  },
  builder: (context) => hostSendsCapture(),
);

/// Sends with the one campaign both captures open.
final hostCampaignSends = HostSendsState(
  history: LivePages(
    items: [
      HostCampaignSendSummary(
        campaignId: 'campaign-trivia',
        name: _name,
        status: 'completed',
        segments: const {},
        templateId: 'next_event',
        templateName: 'Next event',
        audienceCounts: _audience,
        deliveryCounts: _delivery,
        scheduledAt: null,
        dispatchedAt: hostCampaignSentAt,
        activityAt: hostCampaignSentAt,
      ),
    ],
    hasMore: false,
  ),
  historyStatus: HostSendsReadStatus.ready,
  tasks: const LivePages(items: [], hasMore: false),
  tasksStatus: HostSendsReadStatus.ready,
  quota: 2,
  quotaStatus: HostSendsReadStatus.ready,
);

class _Reports extends Fake implements HostAudienceController {
  @override
  Future<HostCampaign> getCampaignReport({
    required String organizerId,
    required String campaignId,
  }) async => HostCampaign(
    organizerId: organizerId,
    campaignId: campaignId,
    status: 'completed',
    revision: 3,
    audienceCounts: _audience,
    deliveryCounts: _delivery,
    senderStatus: 'active',
    templateStatus: 'APPROVED',
    canApprove: false,
    canDispatch: false,
    blockers: const {},
  );
}
