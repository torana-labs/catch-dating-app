import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_dating_app/contexts/audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_dating_app/contexts/connections/data/match_repository.dart';
import 'package:catch_dating_app/contexts/connections/domain/match.dart';
import 'package:catch_dating_app/contexts/events/data/event_repository.dart';
import 'package:catch_dating_app/contexts/messaging/data/conversation_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/chat_message.dart';
import 'package:catch_dating_app/contexts/profiles/data/public_profiles_lookup.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/hosts/people/conversation/conversation_controller.dart';
import 'package:catch_dating_app/hosts/people/conversation/conversation_pages_controller.dart';
import 'package:catch_dating_app/hosts/people/conversation/conversation_people.dart';
import 'package:catch_dating_app/hosts/people/conversation/conversation_state.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'conversation_fixtures.dart';

/// A conversation opened by its id, for a person no loaded inbox page holds
/// yet (#1314): the first pages carry someone else and say there are more.
void main() {
  final event = buildEvent(id: 'event', organizerId: 'org');
  final lateThread = wa('wa-late', 'contact-late', events: ['event']);
  final lateMatch = Match(
    id: 'catch-late',
    user1Id: 'host',
    user2Id: 'late-guest',
    organizerId: 'org',
    conversationType: MatchConversationType.organizerHostInquiry,
    createdAt: DateTime(2026, 9, 10),
    eventIds: const ['event'],
    lastMessagePreview: 'Is the run still on?',
    lastMessageSenderId: 'late-guest',
  );
  final foreignMatch = Match(
    id: 'catch-foreign',
    user1Id: 'host',
    user2Id: 'late-guest',
    organizerId: 'other-org',
    conversationType: MatchConversationType.organizerHostInquiry,
    createdAt: DateTime(2026, 9, 10),
    eventIds: const ['event'],
  );

  ProviderContainer container() {
    final container = ProviderContainer.test(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('host')),
        watchEventsForOrganizerProvider(
          'org',
        ).overrideWith((ref) => Stream.value([event])),
        hostInboxCatchViewModelProvider.overrideWithValue(
          AsyncData(
            ChatsListViewModel(
              newMatches: const [],
              conversations: [
                preview('catch-first', 'first-guest', events: ['event']),
              ],
              totalThreadCount: 1,
            ),
          ),
        ),
        hostWhatsappThreadPagesProvider('org').overrideWithBuild(
          (ref, notifier) => Stream.value(
            LivePages(
              items: [
                wa('wa-first', 'contact-first', events: ['event']),
              ],
              hasMore: true,
            ),
          ),
        ),
        hostPersonWhatsappDetailProvider.overrideWith(
          (ref, args) => Stream.value(
            args == ('org', lateThread.threadId)
                ? HostWhatsappThreadDetail.fromView(
                    organizerId: 'org',
                    summary: lateThread,
                    messages: [
                      HostWhatsappMessage(
                        messageId: 'late-1',
                        direction: HostWhatsappMessageDirection.inbound,
                        body: 'Can I bring a friend?',
                        occurredAt: DateTime(2026, 9, 11),
                      ),
                    ],
                    messagesTruncated: false,
                    now: DateTime(2026, 9, 11, 1),
                  )
                : null,
          ),
        ),
        matchStreamProvider.overrideWith(
          (ref, matchId) => Stream.value(switch (matchId) {
            'catch-late' => lateMatch,
            'catch-foreign' => foreignMatch,
            _ => null,
          }),
        ),
        publicProfilesByIdsProvider.overrideWith(
          (ref, query) async => {
            'late-guest': const PublicProfile(
              uid: 'late-guest',
              name: 'Kavya',
              age: 28,
              gender: Gender.woman,
              city: 'Pune',
            ),
          },
        ),
        watchConversationMessagesProvider.overrideWith(
          (ref, conversationId) => Stream.value([
            ChatMessage(
              id: '$conversationId-1',
              senderId: 'late-guest',
              text: 'Is the run still on?',
              sentAt: DateTime(2026, 9, 10),
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<HostConversationState> open(String selection) async {
    final provider = hostConversationControllerProvider(
      HostConversationRequest(organizerId: 'org', selection: selection),
    );
    final scope = container()..listen(provider, (_, _) {});
    await flushTestEventQueue();
    return scope.read(provider);
  }

  test('a WhatsApp thread beyond the first page opens by its id', () async {
    final state = await open('wa-late');
    expect(state.status, HostConversationStatus.ready);
    expect(state.scope, const HostInboxScope.event('event'));
    expect(state.person!.whatsappThreads.map((t) => t.threadId), ['wa-late']);
    expect(state.messages.map((m) => m.text), ['Can I bring a friend?']);
  });

  test('a Catch conversation beyond the first page opens by its id', () async {
    final state = await open('catch-late');
    expect(state.status, HostConversationStatus.ready);
    expect(state.scope, const HostInboxScope.event('event'));
    expect(state.person!.personId, 'uid:late-guest');
    expect(state.person!.displayName, 'Kavya');
    expect(state.messages.map((m) => m.text), ['Is the run still on?']);
  });

  test(
    'another organizer\'s conversation or an unknown id stays unavailable',
    () async {
      for (final selection in ['catch-foreign', 'missing']) {
        final state = await open(selection);
        expect(
          state.status,
          HostConversationStatus.unavailable,
          reason: selection,
        );
        expect(state.person, isNull, reason: selection);
      }
    },
  );
}
