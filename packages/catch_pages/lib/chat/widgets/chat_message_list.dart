import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/chat/chat_conversation_context.dart';
import 'package:catch_pages/chat/widgets/chat_event_context_copy.dart';
import 'package:catch_pages/chat/widgets/chat_thread_state_body.dart';
import 'package:catch_pages/chat/widgets/message_bubble.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A one-to-one conversation, oldest first: a line on how the two people know
/// each other, then each day's messages under its date. The screen loads the
/// messages and shows `ChatLoadingBody` until they arrive.
///
/// [showEventContext] draws that first line. The top bar names the event.
/// Public for Widgetbook.
class ChatMessageList extends StatelessWidget {
  const ChatMessageList({
    super.key,
    required this.messages,
    required this.currentUid,
    required this.otherName,
    required this.scrollController,
    this.otherPhotoUrl,
    this.event,
    this.conversationContext = ChatConversationContext.match,
    this.showEventContext = false,
  });

  final List<ChatMessage> messages;
  final String? currentUid;
  final String otherName;
  final String? otherPhotoUrl;
  final CatchMessageListController scrollController;
  final Event? event;
  final ChatConversationContext conversationContext;
  final bool showEventContext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final header = showEventContext
        ? CatchChatBubble(
            key: const ValueKey<String>('chat-event-context'),
            text: chatContextLineFor(
              l10n,
              event,
              conversationContext: conversationContext,
              firstDay: messages.firstOrNull?.sentAt,
            ),
            variant: CatchChatBubbleVariant.system,
          )
        : null;
    if (messages.isEmpty) {
      return ChatThreadStateBody(
        CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.chat,
            title: l10n.chatsChatMessageListTitleSayHi,
            message: chatEmptyThreadMessageFor(l10n, conversationContext),
          ),
        ),
        header: header,
      );
    }

    return CatchMessageList<ChatMessage>(
      controller: scrollController,
      messages: messages,
      header: header,
      itemBuilder: (context, msg, previous, _) {
        final sentAt = msg.sentAt;
        final bubble = MessageBubble(
          key: ValueKey<String>('chat-message-${msg.id}'),
          text: msg.text,
          isMe: msg.senderId == currentUid,
          sentAt: sentAt,
          imageUrl: msg.imageUrl,
          isFirstInGroup:
              previous?.senderId != msg.senderId ||
              !_sameMessageDay(previous?.sentAt, sentAt),
          otherName: otherName,
          otherPhotoUrl: otherPhotoUrl,
        );
        // A day's first message carries its date above it.
        if (sentAt == null || _sameMessageDay(previous?.sentAt, sentAt)) {
          return bubble;
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CatchChatBubble(
              key: ValueKey<String>('chat-day-${sentAt.toIso8601String()}'),
              text: AppTimeFormatters.weekdayDayMonth(sentAt),
              variant: CatchChatBubbleVariant.system,
            ),
            bubble,
          ],
        );
      },
    );
  }
}

bool _sameMessageDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
