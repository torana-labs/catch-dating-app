// Event chat fixtures for the Host workspace review test: a three-person
// participant page and an open, manageable room. Copied from
// test/chats/event_chat_participants_widget_test.dart, which the chat redraw
// lane owns; that test can import these once it lands.
import 'package:catch_dating_app/contexts/messaging/domain/event_chat.dart';
import 'package:catch_dating_app/contexts/messaging/domain/event_chat_participant.dart';
import 'package:catch_dating_app/pages/chat/event_chat_controller.dart';
import 'package:catch_dating_app/pages/chat/event_chat_participants_controller.dart';

EventChatParticipantsState fixture({bool empty = false, bool more = false}) =>
    EventChatParticipantsState(
      uid: 'maya',
      page: EventChatParticipantPage(
        items: empty
            ? []
            : const [
                EventChatParticipant(
                  uid: 'maya',
                  displayName: 'Maya Demo',
                  isHost: true,
                ),
                EventChatParticipant(
                  uid: 'sara',
                  displayName: 'Sara RSVP Demo',
                  isHost: false,
                ),
                EventChatParticipant(
                  uid: 'arjun',
                  displayName: 'Arjun Demo',
                  isHost: false,
                ),
              ],
        nextCursor: more
            ? {'after': 'cursor', 'eventId': 'event', 'accountUid': 'maya'}
            : null,
      ),
    );

class FixtureController extends EventChatParticipantsController {
  @override
  Future<EventChatParticipantsState> build(String eventId) async => fixture();
  @override
  void setForeground(bool value) {}
}

class RoomFixtureController extends EventChatController {
  @override
  Future<EventChatState> build(String eventId) async => EventChatState(
    uid: 'maya',
    access: EventChatAccess(
      eventId: eventId,
      title: 'RSVP coffee afternoon',
      organizerId: 'rsvp',
      roomStatus: 'open',
      roomRevision: 1,
      membershipStatus: 'joined',
      membershipRevision: 1,
      canManage: true,
      canJoin: true,
      canReadMessages: true,
      profileClaimRequired: false,
      termsVersion: 'event-chat-v1',
    ),
    messages: const [],
    typing: const [],
    nextBeforeSequence: null,
    receivedAt: DateTime(2026),
    serverTimeMillis: 0,
  );
  @override
  void setForeground(bool value) {}
  @override
  void draftChanged(bool hasText) {}
}

/// The room access a guest gets for one event chat: admitted and joined by
/// default, or admitted but not yet joined when [join] is set.
EventChatAccess roomAccess({bool admitted = true, bool join = false}) =>
    EventChatAccess(
      eventId: 'event',
      title: 'Demo event',
      organizerId: 'org',
      roomStatus: 'open',
      roomRevision: 1,
      membershipStatus: join ? 'notJoined' : 'joined',
      membershipRevision: 1,
      canManage: false,
      canJoin: admitted,
      canReadMessages: admitted && !join,
      profileClaimRequired: false,
      termsVersion: 'event-chat-v1',
    );
