import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/parts/host_choice_card.dart';
import 'package:catch_host_app/people/sends/new_message_body.dart';
import 'package:catch_host_app/people/sends/sends_body.dart';
import 'package:catch_host_app/people/sends/sends_detail_body.dart';
import 'package:catch_host_app/people/sends/sends_state.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _frame(Widget child) => MaterialApp(
  theme: AppTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: CatchRoot(
    child: CatchScreen(body: CatchPageBody(child: child)),
  ),
);

final _announcement = HostAnnouncementSendSummary(
  broadcastId: 'broadcast-1',
  eventId: 'event-1',
  eventName: 'Tuesday Trivia Night',
  audience: 'booked',
  recipientCount: 24,
  sentAt: DateTime(2026, 10, 27, 18),
  partialFailure: true,
  activityAt: DateTime(2026, 10, 27, 18),
);

final _task = HostManualSendTask(
  organizerId: 'org',
  taskId: 'task-1',
  contactId: 'contact-1',
  displayName: 'Rhea Kapoor',
  status: HostManualSendTaskStatus.queued,
  active: true,
  revision: 1,
  phoneE164: '+919800000001',
  prefillText: 'See you tonight',
  openCount: 0,
  createdAt: DateTime(2026, 10, 27),
  updatedAt: DateTime(2026, 10, 27),
  openedAt: null,
  expiresAt: DateTime(2026, 11, 26),
);

void main() {
  testWidgets('history lists sends, the handoff queue and Load more', (
    tester,
  ) async {
    final opened = <HostSendSummary>[];
    final replanned = <List<HostManualSendTask>>[];
    await tester.pumpWidget(
      _frame(
        HostSendsBody(
          state: HostSendsState(
            history: LivePages(items: [_announcement], hasMore: true),
            historyStatus: HostSendsReadStatus.ready,
            tasks: LivePages(items: [_task, _task], hasMore: false),
            tasksStatus: HostSendsReadStatus.ready,
          ),
          onChoose: () {},
          onSettings: () {},
          onOpen: opened.add,
          onLoadMore: () {},
          onOpenTask: (_) {},
          onReplan: replanned.add,
          onLoadMoreTasks: () {},
          onRetry: () {},
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    expect(
      find.text(
        'Some deliveries need attention · Booked · 24 people · Tue, 27 Oct',
      ),
      findsOneWidget,
    );
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    expect(find.text('Load more'), findsOneWidget);
    // Unknown setup keeps WhatsApp settings on offer.
    expect(find.text('WhatsApp'), findsOneWidget);
    await tester.tap(find.text('Tuesday Trivia Night'));
    await tester.tap(find.text('Check options'));
    expect(opened.single, same(_announcement));
    expect(replanned.single.single.taskId, 'task-1');
  });

  testWidgets('row status stacks under the details at phone width and text '
      'scale 2', (tester) async {
    tester.view.physicalSize = const Size(375, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = HostManualSendTask(
      organizerId: 'org',
      taskId: 'task-2',
      contactId: 'contact-2',
      displayName: 'Ishaan Mehta',
      status: HostManualSendTaskStatus.handoffOpened,
      active: true,
      revision: 1,
      phoneE164: '+919800000002',
      prefillText: 'See you tonight',
      openCount: 1,
      createdAt: DateTime(2026, 10, 27),
      updatedAt: DateTime(2026, 10, 27),
      openedAt: DateTime(2026, 10, 27),
      expiresAt: DateTime(2026, 11, 26),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 1600),
          textScaler: TextScaler.linear(2),
        ),
        child: _frame(
          HostSendsBody(
            state: HostSendsState(
              history: LivePages(items: [_announcement], hasMore: false),
              historyStatus: HostSendsReadStatus.ready,
              tasks: LivePages(items: [opened], hasMore: false),
              tasksStatus: HostSendsReadStatus.ready,
            ),
            onChoose: () {},
            onSettings: () {},
            onOpen: (_) {},
            onLoadMore: () {},
            onOpenTask: (_) {},
            onReplan: (_) {},
            onLoadMoreTasks: () {},
            onRetry: () {},
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(tester.takeException(), isNull);
    final status = tester.getTopLeft(find.textContaining('\nWhatsApp opened'));
    final title = tester.getTopLeft(find.text('Ishaan Mehta'));
    expect(status.dy, greaterThan(title.dy));
    expect(status.dx, title.dx);
    final partial = tester.getTopLeft(
      find.text(
        'Some deliveries need attention · Booked · 24 people · Tue, 27 Oct',
      ),
    );
    expect(partial.dx, tester.getTopLeft(find.text('Tuesday Trivia Night')).dx);
  });

  testWidgets('a send says who got it, and its status only when it matters', (
    tester,
  ) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    HostCampaignSendSummary campaign(String status, {String? template}) =>
        HostCampaignSendSummary(
          campaignId: 'campaign-1',
          name: 'November invite',
          status: status,
          savedAudienceName: 'Trivia regulars',
          segments: const {},
          templateId: 'template_8f2',
          templateName: template,
          audienceCounts: const HostCampaignCounts({'reachable': 40}),
          deliveryCounts: const HostCampaignCounts({}),
          scheduledAt: null,
          dispatchedAt: null,
          activityAt: DateTime(2026, 10, 24),
        );
    String said(HostSendSummary send) => hostSendSupport(l10n, send);
    const sent = 'Trivia regulars · 40 people · Sat, 24 Oct';

    expect(said(campaign('completed')), sent);
    expect(said(campaign('scheduled')), 'Scheduled · $sent');
    expect(
      said(campaign('partiallyFailed')),
      'Some deliveries need attention · $sent',
    );
    expect(
      said(campaign('completed', template: 'Weekly invite')),
      'Trivia regulars · 40 people · Weekly invite · Sat, 24 Oct',
    );
    for (final status in [
      'draft', 'previewed', 'approved', 'scheduled', 'resolving', //
      'sending', 'cancelled', 'blocked',
    ]) {
      expect(
        hostSendTrouble(l10n, campaign(status)),
        allOf(isNot(status), isNot('Status unavailable')),
      );
    }
    for (final (audience, words) in [
      ('booked', 'Booked'),
      ('prospective', 'Waitlist'),
      ('everyone', 'Booked and waitlist'),
    ]) {
      expect(
        said(
          HostAnnouncementSendSummary(
            broadcastId: 'b',
            eventId: 'e',
            eventName: 'Tuesday Trivia Night',
            audience: audience,
            recipientCount: 24,
            sentAt: DateTime(2026, 10, 27),
            partialFailure: false,
            activityAt: DateTime(2026, 10, 27),
          ),
        ),
        '$words · 24 people · Tue, 27 Oct',
      );
    }
  });

  testWidgets('choosing what to send shows what can start now', (tester) async {
    final event = buildEvent(organizerId: 'org');
    var announced = 0;
    await tester.pumpWidget(
      _frame(
        HostNewMessageBody(
          state: HostSendsState(
            setup: const HostMessagingSetup(
              organizerId: 'org',
              providerConfigured: false,
              embeddedSignup: HostWhatsappEmbeddedSignupConfig(
                appId: null,
                configId: null,
                graphVersion: null,
              ),
              connection: null,
              templates: [],
            ),
            setupStatus: HostSendsReadStatus.ready,
            quota: 0,
            quotaStatus: HostSendsReadStatus.ready,
            announcement: HostSendsAnnouncement(
              status: HostSendsAnnouncementStatus.ready,
              event: event,
              booked: 3,
              prospective: 2,
            ),
          ),
          onConversation: () {},
          onGroup: () {},
          onEvent: () => announced++,
          onFollowers: () {},
          onSetUpWhatsapp: () {},
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Reply to someone'), findsOneWidget);
    // A provider that is not configured hides the group message.
    expect(find.text('Message a saved group'), findsNothing);
    expect(find.textContaining('3 booked'), findsOneWidget);
    expect(find.text('You have used this week’s updates'), findsOneWidget);
    final followers = tester.widget<HostChoiceCard>(
      find.byKey(const ValueKey<String>('host-send-intent-follower-update')),
    );
    expect(followers.onTap, isNull);
    await tester.tap(find.text('Message an event’s guests'));
    expect(announced, 1);
  });

  testWidgets('an announcement report shows its reach and partial delivery', (
    tester,
  ) async {
    await tester.pumpWidget(_frame(HostSendsReportBody(send: _announcement)));
    await pumpFeatureUi(tester);
    expect(find.text('Tuesday Trivia Night'), findsOneWidget);
    expect(find.textContaining('24 people'), findsOneWidget);
    expect(
      find.textContaining('Some deliveries need attention'),
      findsOneWidget,
    );
  });
}
