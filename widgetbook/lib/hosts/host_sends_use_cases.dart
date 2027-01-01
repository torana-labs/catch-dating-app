import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/sends/campaign_loading_section.dart';
import 'package:catch_host_app/people/sends/campaign_screen.dart';
import 'package:catch_host_app/people/sends/new_message_body.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_detail_body.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_organizers/domain/follower_update_allowance.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/People/Sends';

final _sent = DateTime(2026, 10, 27, 18);

final _announcement = HostAnnouncementSendSummary(
  broadcastId: 'broadcast-1',
  eventId: 'event-1',
  eventName: 'Tuesday Trivia Night',
  audience: 'booked',
  recipientCount: 24,
  sentAt: _sent,
  partialFailure: false,
  activityAt: _sent,
);

final _task = HostManualSendTask(
  organizerId: 'preview-organizer',
  taskId: 'task-1',
  contactId: 'contact-1',
  displayName: 'Rhea Kapoor',
  status: HostManualSendTaskStatus.handoffOpened,
  active: true,
  revision: 1,
  phoneE164: '+919800000001',
  prefillText: 'See you tonight',
  openCount: 1,
  createdAt: _sent,
  updatedAt: _sent,
  openedAt: _sent,
  expiresAt: _sent.add(const Duration(days: 30)),
);

final _state = HostSendsState(
  history: LivePages(items: [_announcement], hasMore: true),
  historyStatus: HostSendsReadStatus.ready,
  tasks: LivePages(items: [_task], hasMore: false),
  tasksStatus: HostSendsReadStatus.ready,
  quota: 2,
  quotaStatus: HostSendsReadStatus.ready,
);

final _campaign = HostCampaign.fromCallableData({
  'organizerId': 'preview-organizer',
  'campaignId': 'campaign-1',
  'status': 'previewed',
  'revision': 1,
  'audienceCounts': {
    'total': 120,
    'reachable': 96,
    'optedOut': 14,
    'unknown': 10,
  },
  'deliveryCounts': <String, int>{},
  'senderStatus': 'active',
  'templateStatus': 'APPROVED',
  'canApprove': true,
  'canDispatch': false,
  'blockers': <String>[],
});

Widget _phone(Widget child) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(
    child: CatchScreen(body: CatchPageBody(child: child)),
  ),
);

@widgetbook.UseCase(
  name: 'History and handoffs',
  type: HostSendsBody,
  path: _path,
)
Widget sendsHistory(BuildContext context) => _phone(
  HostSendsBody(
    state: _state,
    onChoose: () {},
    onSettings: () {},
    onOpen: (_) {},
    onLoadMore: () {},
    onOpenTask: (_) {},
    onReplan: (_) {},
    onLoadMoreTasks: () {},
    onRetry: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Needs your send',
  type: HostSendsQueueSection,
  path: _path,
)
Widget sendsQueue(BuildContext context) => _phone(
  HostSendsQueueSection(
    state: _state,
    onOpenTask: (_) {},
    onReplan: (_) {},
    onLoadMore: () {},
    onRetry: () {},
  ),
);

@widgetbook.UseCase(name: 'What to send', type: HostNewMessageBody, path: _path)
Widget sendsChoose(BuildContext context) => _phone(
  HostNewMessageBody(
    state: _state,
    onConversation: () {},
    onGroup: () {},
    onEvent: () {},
    onFollowers: () {},
    onSetUpWhatsapp: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Announcement sent',
  type: HostSendsReportBody,
  path: _path,
)
Widget sendsReport(BuildContext context) =>
    _phone(HostSendsReportBody(send: _announcement));

@widgetbook.UseCase(
  name: 'Previewed, ready to approve',
  type: HostSendsCampaignSection,
  path: _path,
)
Widget sendsCampaignReport(BuildContext context) => _phone(
  HostSendsCampaignSection(
    campaign: _campaign,
    onApprove: () {},
    onRefresh: () {},
    onNew: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Setup loading',
  type: HostCampaignScreen,
  path: _path,
)
Widget sendsCampaignBody(BuildContext context) => ProviderScope(
  overrides: [
    hostMessagingSetupProvider(
      'preview-organizer',
    ).overrideWithValue(const AsyncLoading()),
  ],
  child: _phone(
    HostCampaignScreen(organizer: buildOrganizer(id: 'preview-organizer')),
  ),
);

@widgetbook.UseCase(
  name: 'Loading',
  type: HostCampaignLoadingSection,
  path: _path,
)
Widget sendsCampaignLoadingSection(BuildContext context) =>
    _phone(const HostCampaignLoadingSection());

@widgetbook.UseCase(
  name: 'Opened in WhatsApp',
  type: HostManualSendSheet,
  path: _path,
)
Widget sendsTaskSheet(BuildContext context) => _phone(
  HostManualSendSheet(
    task: _task,
    onOpenWhatsapp: (task, {required stillOpen}) async => task,
    onMark: (_, _) async {},
  ),
);

@widgetbook.UseCase(
  name: 'Check options results',
  type: HostManualSendReplanSheet,
  path: _path,
)
Widget sendsReplanSheet(BuildContext context) =>
    _phone(HostManualSendReplanSheet(tasks: [_task], results: const {}));

@widgetbook.UseCase(name: 'Compose', type: HostFollowerUpdateSheet, path: _path)
Widget sendsFollowerSheet(BuildContext context) => _phone(
  HostFollowerUpdateSheet(
    remainingQuota: 2,
    weeklyQuota: 3,
    requestIdFactory: () => 'preview',
    onSubmit: ({required requestId, required text}) async => null,
  ),
);

@widgetbook.UseCase(
  name: 'No WhatsApp updates left',
  type: HostFollowerUpdateSheet,
  path: _path,
)
Widget sendsFollowerSheetAppOnly(BuildContext context) => _phone(
  HostFollowerUpdateSheet(
    remainingQuota: 2,
    weeklyQuota: 3,
    whatsapp: FollowerWhatsappAllowance(
      limit: 4,
      days: 30,
      left: 0,
      nextAt: DateTime(2027, 2, 3, 18, 30),
    ),
    requestIdFactory: () => 'preview',
    onSubmit: ({required requestId, required text}) async => null,
  ),
);

@widgetbook.UseCase(name: 'Signed out', type: HostSendsScreen, path: _path)
Widget sendsScreen(BuildContext context) => ProviderScope(
  overrides: [uidProvider.overrideWithValue(const AsyncData(null))],
  child: const SizedBox(
    width: WidgetbookPreviewLayout.phoneChromeWidth,
    height: WidgetbookPreviewLayout.hostEditorViewportHeight,
    child: HostSendsScreen(),
  ),
);
