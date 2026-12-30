import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_contact_message.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_host_app/people/compose_state.dart';
import 'package:catch_host_app/people/conversation/conversation_body.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/group_thread_body.dart';
import 'package:catch_host_app/people/messages_body.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/parts/group_thread_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

HostAnnouncementSendSummary _announcement(
  String id,
  String audience,
  DateTime at,
) => HostAnnouncementSendSummary(
  broadcastId: id,
  eventId: 'trivia',
  eventName: 'Tuesday Trivia Night',
  audience: audience,
  recipientCount: 5,
  sentAt: at,
  partialFailure: false,
  activityAt: at,
);

HostCampaignSendSummary _campaign(
  String id, {
  required String status,
  String? audienceId,
  DateTime? dispatchedAt,
}) => HostCampaignSendSummary(
  campaignId: id,
  name: 'Campaign $id',
  status: status,
  savedAudienceId: audienceId,
  savedAudienceName: audienceId == null ? null : 'Regulars',
  segments: const {},
  templateId: 't',
  templateName: null,
  audienceCounts: const HostCampaignCounts({'total': 10}),
  deliveryCounts: const HostCampaignCounts({'delivered': 3, 'read': 4}),
  scheduledAt: null,
  dispatchedAt: dispatchedAt,
  activityAt: DateTime(2026, 10, 20),
);

void main() {
  test('sends make one thread per audience, oldest message first', () {
    final threads = composeHostGroupThreads(
      now: peopleNow,
      postTexts: const {},
      events: [composeEvent],
      sends: [
        _announcement('b2', 'booked', DateTime(2026, 10, 27)),
        _announcement('b1', 'booked', DateTime(2026, 10, 26)),
        _announcement('w1', 'prospective', DateTime(2026, 10, 25)),
        _campaign(
          'c1',
          status: 'completed',
          audienceId: 'a',
          dispatchedAt: DateTime(2026, 10, 24),
        ),
        _campaign('c2', status: 'draft', audienceId: 'a'),
        _campaign('gone', status: 'cancelled', audienceId: 'b'),
      ],
    );
    expect(threads.map((thread) => thread.audience), [
      HostGroupAudience.guests,
      HostGroupAudience.waitlist,
      HostGroupAudience.savedAudience,
    ]);
    expect(threads.first.messages.map((message) => message.id), ['b1', 'b2']);
    expect(threads[1].composeAudience, HostComposeAudience.waitlist);
    expect(threads.first.canWrite, isTrue);

    final campaigns = threads.last.messages;
    expect(campaigns.map((message) => message.draft), [true, false]);
    // Someone who read it was reached too.
    expect(campaigns.last.delivered, 7);
    expect(campaigns.last.read, 4);
    expect(campaigns.first.delivered, isNull);
  });

  test('Unread hides groups, and one event keeps its own by segment', () {
    final guests = groupThreads.first;
    bool shown(
      HostGroupThread thread, {
      HostMessagesFilter filter = HostMessagesFilter.all,
      HostInboxScope? scope,
      HostInboxAudienceSegment segment = HostInboxAudienceSegment.booked,
    }) => thread.matches(filter: filter, scope: scope, segment: segment);

    for (final thread in groupThreads) {
      expect(shown(thread), isTrue);
      expect(shown(thread, filter: HostMessagesFilter.unread), isFalse);
      expect(shown(thread, scope: const HostInboxScope.general()), isFalse);
    }
    expect(shown(guests, filter: HostMessagesFilter.tonight), isTrue);
    const trivia = HostInboxScope.event('trivia');
    expect(shown(guests, scope: trivia), isTrue);
    expect(
      shown(
        guests,
        scope: trivia,
        segment: HostInboxAudienceSegment.prospective,
      ),
      isFalse,
    );
    expect(shown(guests, scope: const HostInboxScope.event('x')), isFalse);
  });

  testWidgets('group threads sit among the conversations by time, with their '
      'size and a square mark', (tester) async {
    final opened = <HostGroupThread>[];
    await pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: messagesState(),
        now: peopleNow,
        onFilters: () {},
        onClearFilters: () {},
        onOpenThread: (_) {},
        onOpenGroup: opened.add,
        onRetry: () {},
        onNewMessage: () {},
      ),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final order = [
      'Zoya Merchant',
      'Ishaan Bose',
      'Tuesday Trivia Night',
      'Rhea Kapoor',
      'Followers',
      'Aanya Sharma',
      'Tara Menon',
      'Trivia regulars',
    ].map(top).toList();
    expect(order, [...order]..sort());

    expect(find.text('28 people'), findsOneWidget);
    // The kind of audience is a badge; Followers' own name says it.
    expect(
      tester
          .widgetList<CatchBadge>(
            find.descendant(
              of: find.byType(HostGroupThreadRow),
              matching: find.byType(CatchBadge),
            ),
          )
          .map((badge) => badge.label),
      ['Guests', 'Saved group'],
    );
    // No words the app cannot read; the words it can.
    expect(find.text('You sent an announcement'), findsOneWidget);
    expect(find.textContaining('You: Doors open at 7:30'), findsOneWidget);
    // Circles are people.
    final mark = tester.widget<CatchAvatar>(
      find.descendant(
        of: find.byKey(ValueKey('host-message-${groupThreads.first.id}')),
        matching: find.byType(CatchAvatar),
      ),
    );
    expect(mark.variant, CatchAvatarVariant.square);
    expect(find.text('TT'), findsOneWidget);

    expect(
      find.bySemanticsLabel(
        'Tuesday Trivia Night, Guests, You sent an announcement, 6:20 PM, '
        '28 people',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Tuesday Trivia Night'));
    expect(opened.single.eventId, 'trivia');
  });

  Future<void> pumpThread(
    WidgetTester tester,
    HostGroupThread thread, {
    ValueChanged<HostGroupThread>? onWrite,
    ValueChanged<String>? onCampaign,
    Size size = const Size(320, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPeopleBody(
      tester,
      SizedBox(
        height: 700,
        child: HostGroupThreadBody(
          threads: HostGroupThreads(threads: [thread]),
          threadId: thread.id,
          onBack: () {},
          onWrite: onWrite ?? (_) {},
          onCampaign: onCampaign ?? (_) {},
          onMore: () {},
          onRetry: () {},
        ),
      ),
      size: size,
    );
  }

  testWidgets('an update is a solid bubble with how it landed, newest at the '
      'bottom', (tester) async {
    final written = <HostGroupThread>[];
    await pumpThread(tester, groupThreads[1], onWrite: written.add);
    final bubbles = tester
        .widgetList<CatchChatBubble>(find.byType(CatchChatBubble))
        .where((bubble) => bubble.variant == CatchChatBubbleVariant.mine);
    expect(bubbles, hasLength(2));
    expect(bubbles.every((bubble) => !bubble.outlined), isTrue);
    expect(find.text('5:30 PM · Delivered to 141 of 143'), findsOneWidget);
    expect(
      tester.getTopLeft(find.textContaining('Doors open')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('New dates')).dy),
    );
    await tester.tap(find.text('Write a message'));
    expect(written.single.audience, HostGroupAudience.followers);
  });

  testWidgets('an announcement says it went out and to how many, never as a '
      'message bubble', (tester) async {
    await pumpThread(tester, groupThreads.first);
    expect(
      find.text('You sent an announcement\n6:20 PM · Sent to 28 people'),
      findsOneWidget,
    );
    expect(
      tester
          .widgetList<CatchChatBubble>(find.byType(CatchChatBubble))
          .every((b) => b.variant == CatchChatBubbleVariant.system),
      isTrue,
    );
  });

  testWidgets('a campaign opens its report', (tester) async {
    final opened = <String>[];
    await pumpThread(tester, groupThreads.last, onCampaign: opened.add);
    expect(
      find.text('11:00 AM · Delivered to 38 of 40 · 26 read'),
      findsOneWidget,
    );
    await tester.tap(find.text('You sent November regulars invite'));
    expect(opened, ['campaign-1']);
  });

  testWidgets('a message a guest received from a rule or a group is outlined '
      'with its label', (tester) async {
    HostContactMessage received(
      HostContactMessageKind kind, {
      String? text,
      String? name,
      int? recipientCount,
      HostContactMessageDelivery delivery = HostContactMessageDelivery.sent,
    }) => HostContactMessage(
      messageId: kind.name,
      kind: kind,
      channel: HostContactMessageChannel.whatsapp,
      name: name,
      text: text,
      recipientCount: recipientCount,
      delivery: delivery,
      sentAt: DateTime(2026, 10, 27, 18),
    );
    await pumpPeopleBody(
      tester,
      Column(
        children: [
          for (final message in [
            received(
              HostContactMessageKind.automatic,
              text: 'See you tomorrow.',
              name: 'Day-before reminder',
            ),
            received(
              HostContactMessageKind.eventUpdate,
              text: 'Doors open at 7:30.',
              name: 'Supper',
              recipientCount: 28,
              delivery: HostContactMessageDelivery.failed,
            ),
            received(
              HostContactMessageKind.campaign,
              name: 'January list',
              recipientCount: 40,
              delivery: HostContactMessageDelivery.unconfirmed,
            ),
          ])
            HostReceivedMessageBubble(message: message),
        ],
      ),
    );
    expect(find.text('Automatic · Day-before reminder'), findsOneWidget);
    expect(find.text('Supper · Sent to all 28 guests'), findsOneWidget);
    expect(find.text('Not delivered'), findsOneWidget);
    // Its words were not kept, so it is a plain line saying what went out.
    expect(
      find.text(
        'January list · Sent to 40 people\n'
        'WhatsApp · 6:00 PM · Delivery not confirmed',
      ),
      findsOneWidget,
    );
    expect(
      [
        for (final bubble in tester.widgetList<CatchChatBubble>(
          find.byType(CatchChatBubble),
        ))
          bubble.outlined,
      ],
      [true, true, false],
    );
  });

  testWidgets('the list and every thread hold at 320 px and double text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final thread in groupThreads) {
      await pumpThread(tester, thread);
      expect(
        MediaQuery.textScalerOf(
          tester.element(find.byType(HostGroupThreadBody)),
        ).scale(10),
        20,
      );
      expect(tester.takeException(), isNull);
    }
    await pumpPeopleBody(
      tester,
      HostMessagesBody(
        state: messagesState(),
        now: peopleNow,
        onFilters: () {},
        onClearFilters: () {},
        onOpenThread: (_) {},
        onRetry: () {},
        onNewMessage: () {},
      ),
      size: const Size(320, 800),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('6:20 PM · 28 people'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Guests')).dy,
      greaterThan(tester.getTopLeft(find.text('Tuesday Trivia Night')).dy),
    );
  });

  test('a thread is titled by its name alone, with its audience and size '
      'above it', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    HostGroupThread thread(HostGroupAudience audience, {int? people}) =>
        HostGroupThread(
          id: 'group:x',
          audience: audience,
          name: audience == HostGroupAudience.followers ? '' : 'Quiz Night',
          messages: [
            HostGroupMessage(
              id: 'm',
              kind: HostGroupMessageKind.announcement,
              at: peopleNow,
              people: people,
            ),
          ],
        );
    for (final (audience, title, kind, size) in [
      (HostGroupAudience.guests, 'Quiz Night', 'Guests', '28 guests'),
      (
        HostGroupAudience.waitlist,
        'Quiz Night',
        'Waitlist',
        '28 on the waitlist',
      ),
      (
        HostGroupAudience.everyone,
        'Quiz Night',
        'Guests and waitlist',
        '28 people, guests and waitlist',
      ),
      (
        HostGroupAudience.savedAudience,
        'Quiz Night',
        'Saved group',
        '28 people',
      ),
      (HostGroupAudience.followers, 'Followers', null, '28 followers'),
      (HostGroupAudience.campaign, 'Quiz Night', null, '28 people'),
    ]) {
      final known = thread(audience, people: 28);
      expect(hostGroupThreadTitle(l10n, known), title);
      expect(hostGroupThreadKind(l10n, known), kind);
      expect(hostGroupThreadSize(l10n, known), size);
      // The kind alone when the size is not known.
      expect(hostGroupThreadSize(l10n, thread(audience)), kind);
    }
  });

  testWidgets('beside the list the pane names the audience and its size', (
    tester,
  ) async {
    await pumpPeopleBody(
      tester,
      SizedBox(
        height: 700,
        child: HostGroupThreadBody(
          threads: HostGroupThreads(threads: groupThreads),
          threadId: groupThreads.first.id,
          presentation: HostConversationPresentation.pane,
          onBack: () {},
          onWrite: (_) {},
          onCampaign: (_) {},
          onMore: () {},
          onRetry: () {},
        ),
      ),
    );
    final header = tester.widget<CatchPaneHeader>(find.byType(CatchPaneHeader));
    expect(header.title, 'Tuesday Trivia Night');
    expect(header.note, '28 guests');
  });

  testWidgets('a group nothing went to says so above Write, and a failed or '
      'unfinished read never looks empty', (tester) async {
    const id = '${hostGroupThreadPrefix}event:supper:guests';
    final written = <HostGroupThread>[];
    var retried = 0;
    var more = 0;
    Future<void> show(HostGroupThreads threads) => pumpPeopleBody(
      tester,
      SizedBox(
        height: 700,
        child: HostGroupThreadBody(
          threads: threads,
          threadId: id,
          onBack: () {},
          onWrite: written.add,
          onCampaign: (_) {},
          onMore: () => more += 1,
          onRetry: () => retried += 1,
        ),
      ),
    );

    await show(const HostGroupThreads());
    expect(find.text('Nothing sent here yet'), findsOneWidget);
    await tester.tap(find.text('Write a message'));
    expect(written.single.eventId, 'supper');

    await show(const HostGroupThreads(loading: true));
    expect(find.text('Nothing sent here yet'), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);

    await show(HostGroupThreads(failed: true, error: StateError('refused')));
    expect(find.text('Nothing sent here yet'), findsNothing);
    expect(find.text('We couldn’t load messages'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    await show(const HostGroupThreads(more: HostMessagesMore.more));
    expect(find.text('Nothing sent here yet'), findsNothing);
    expect(find.text('Still looking'), findsOneWidget);
    await tester.tap(find.text('Keep looking'));
    expect(more, 1);
  });

  testWidgets('on a phone the top bar has the name, with the audience and its '
      'size above it', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: hostPeopleCaptureOverrides(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: hostGroupThreadCapture(0),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(
      tester.getRect(find.text('28 guests')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Tuesday Trivia Night')).top),
    );
    expect(find.byType(CatchPaneHeader), findsNothing);
  });
}
