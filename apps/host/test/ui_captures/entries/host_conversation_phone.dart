import 'package:catch_connections/domain/match.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/people/people_fixtures.dart';

final _request = HostConversationRequest(
  organizerId: peopleOrganizer.id,
  selection: 'uid:zm',
);

final _sent = DateTime(2026, 10, 27, 18, 40);

final _person = HostInboxPerson(
  organizerId: peopleOrganizer.id,
  personId: 'uid:zm',
  scope: HostInboxScope.event(composeEvent.id),
  booked: true,
  catchThreads: [
    ChatThreadPreview(
      match: Match(
        id: 'chat-1',
        user1Id: 'host',
        user2Id: 'zm',
        organizerId: peopleOrganizer.id,
        conversationType: MatchConversationType.organizerHostInquiry,
        createdAt: DateTime(2026, 10, 20),
        eventIds: [composeEvent.id],
      ),
      matchId: 'chat-1',
      otherUid: 'zm',
      displayName: 'Zoya Merchant',
      photoUrl: null,
      previewText: 'Can I bring my sister?',
      timestamp: _sent,
      unreadCount: 1,
      hasConversation: true,
      eventIds: [composeEvent.id],
    ),
  ],
  whatsappThreads: const [],
);

final _state = HostConversationState(
  status: HostConversationStatus.ready,
  person: _person,
  scope: HostInboxScope.event(composeEvent.id),
  eventTitle: 'Tuesday Trivia Night',
  routes: const [
    HostConversationRoute(
      key: 'catch:chat-1',
      channel: HostConversationChannel.catchApp,
      sourceId: 'chat-1',
      available: true,
    ),
  ],
  older: const [HostConversationOlder(conversationId: 'chat-1')],
  messages: [
    for (final (index, (text, mine)) in [
      ('Hi! Is there parking near the venue?', false),
      ('Yes, the lot behind the building is free after 7.', true),
      ('Can I bring my sister? She’s visiting till Sunday.', false),
    ].indexed)
      HostConversationMessage(
        id: 'catch:chat-1/$index',
        text: text,
        mine: mine,
        channel: HostConversationChannel.catchApp,
        sentAt: _sent.add(Duration(minutes: index * 4)),
      ),
  ],
);

/// Drafts in which the last reply did not go out.
HostReplyDrafts _failedReply() {
  final drafts = HostReplyDrafts();
  final key = '${_person.key}/${composeEvent.id}';
  final operation = drafts.begin(
    key,
    'Yes, bring her along!',
    route: 'catch:chat-1',
  );
  return drafts..finish(key, operation!, failure: StateError('offline'));
}

/// A guest's conversation with the organizer, and the same one after a reply
/// that did not go out.
final hostConversationCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_conversation_phone',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _overrides,
    builder: (_) => _conversation(HostReplyDrafts()),
  ),
  ScreenCaptureEntry(
    id: 'host_conversation_failed',
    routeIds: const <String>['hostInboxScreen'],
    device: CaptureDevice.claudePhone390,
    providerOverrides: _overrides,
    builder: (_) => _conversation(_failedReply()),
  ),
];

final _overrides = [
  hostConversationControllerProvider(_request).overrideWithValue(_state),
];

HostConversationScreen _conversation(HostReplyDrafts drafts) =>
    HostConversationScreen(request: _request, drafts: drafts, onBack: () {});
