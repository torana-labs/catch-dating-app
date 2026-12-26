import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/chat/chat_conversation_context.dart';
import 'package:catch_pages/chat/widgets/chat_event_context_copy.dart';
import 'package:catch_pages/chat/widgets/chat_message_list.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();

void main() {
  final dinner = _event(activityKind: ActivityKind.dinner);

  test('the first line says how they met and when, never the event name', () {
    expect(chatContextLineFor(_l10n, dinner), 'Met at dinner · Fri 29 May');
    expect(chatContextLineFor(_l10n, null), 'You met at an event');
  });

  test('every activity has its own words or the plain line', () {
    for (final kind in ActivityKind.values) {
      final line = chatContextStampFor(_l10n, _event(activityKind: kind));
      expect(line, isNotEmpty);
      if (kind != ActivityKind.openActivity) {
        expect(line, isNot('You met at an event'), reason: kind.name);
      }
    }
  });

  test('the date is left to the day line when both are the same day', () {
    expect(
      chatContextLineFor(
        _l10n,
        dinner,
        firstDay: DateTime(2026, 5, 29, 23, 10),
      ),
      'Met at dinner',
    );
    expect(
      chatContextLineFor(_l10n, dinner, firstDay: DateTime(2026, 5, 30)),
      'Met at dinner · Fri 29 May',
    );
  });

  test('a chat with a host is about the event, on both sides', () {
    for (final side in const [
      ChatConversationContext.contactedHost,
      ChatConversationContext.attendeeInquiry,
    ]) {
      expect(
        chatContextLineFor(_l10n, dinner, conversationContext: side),
        'Event question · Fri 29 May',
      );
    }
    expect(
      chatEmptyThreadMessageFor(_l10n, ChatConversationContext.contactedHost),
      'Ask anything about the event.',
    );
    expect(
      chatEmptyThreadMessageFor(_l10n, ChatConversationContext.attendeeInquiry),
      'Reply about the event.',
    );
    expect(
      chatEmptyThreadMessageFor(_l10n, ChatConversationContext.match),
      isNull,
    );
  });

  for (final (name, messages) in [
    ('an empty chat', const <ChatMessage>[]),
    (
      'a chat with messages',
      [
        ChatMessage(
          id: 'm1',
          senderId: 'guest-2',
          text: 'Good food.',
          sentAt: DateTime(2026, 5, 30, 9),
        ),
      ],
    ),
  ]) {
    testWidgets('$name opens on one line and leaves the names to the bar', (
      tester,
    ) async {
      final scroll = CatchMessageListController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ChatMessageList(
              messages: messages,
              currentUid: 'guest-1',
              otherName: 'Mira',
              scrollController: scroll,
              event: dinner,
              showEventContext: true,
            ),
          ),
        ),
      );

      expect(find.text('Met at dinner · Fri 29 May'), findsOneWidget);
      expect(find.textContaining(dinner.title), findsNothing);
      expect(find.textContaining('Mira'), findsNothing);
    });
  }
}

Event _event({required ActivityKind activityKind}) {
  return Event(
    id: 'event-1',
    organizerId: 'club-1',
    startTime: DateTime(2026, 5, 29, 19),
    endTime: DateTime(2026, 5, 29, 21),
    meetingPoint: 'Gallery',
    meetingLocation: const EventMeetingLocation(
      name: 'Gallery',
      latitude: 19.0596,
      longitude: 72.8295,
    ),
    startingPointLat: 19.0596,
    startingPointLng: 72.8295,
    eventFormat: EventFormatSnapshot.fromActivityKind(activityKind),
    distanceKm: 0,
    pace: PaceLevel.easy,
    capacityLimit: 12,
    description: 'A small dinner.',
    priceInPaise: 0,
  );
}
