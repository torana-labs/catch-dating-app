import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/messaging/domain/chat_message.dart';
import 'package:catch_dating_app/pages/chat/chat_conversation_context.dart';
import 'package:catch_dating_app/pages/chat/widgets/chat_event_context_copy.dart';
import 'package:catch_dating_app/pages/chat/widgets/chat_event_context_header.dart';
import 'package:catch_dating_app/pages/chat/widgets/message_bubble.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A one-to-one conversation, oldest first: where the two people met, then
/// each day's messages under its date. An empty chat says how they know each
/// other. The screen loads the messages; [ChatMessageSkeleton] and
/// [ChatMessageErrorState] stand in until they arrive.
///
/// [showEventContext] puts the event the chat came from at the top.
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
        ? ChatEventContextHeader(
            event: event,
            conversationContext: conversationContext,
          )
        : null;
    if (messages.isEmpty) {
      return CatchScrollView(
        controller: scrollController,
        child: CatchPageBody(
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              ?header,
              CatchEmptyState(
                icon: CatchIcons.chat,
                title: l10n.chatsChatMessageListTitleSayHi,
                message: chatEmptyThreadMessageFor(
                  event: event,
                  otherName: otherName,
                  conversationContext: conversationContext,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return CatchMessageList<ChatMessage>(
      controller: scrollController,
      messages: messages,
      header: header,
      itemBuilder: (context, msg, previous, next) {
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
          isLastInGroup:
              next?.senderId != msg.senderId ||
              !_sameMessageDay(next?.sentAt, sentAt),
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

/// The thread's loading shape, drawn from real bubbles.
class ChatMessageSkeleton extends StatelessWidget {
  const ChatMessageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageBody(
      child: CatchSkeleton.content(
        child: CatchStack(
          children: [
            for (final mine in const [false, false, true, false, true])
              CatchChatBubble(
                text: l10n.chatsChatMessageListTitleSayHi,
                variant: mine
                    ? CatchChatBubbleVariant.mine
                    : CatchChatBubbleVariant.theirs,
              ),
          ],
        ),
      ),
    );
  }
}

/// The thread could not load; [onRetry] reads it again.
class ChatMessageErrorState extends StatelessWidget {
  const ChatMessageErrorState({super.key, required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchErrorState(
      retryLabel: l10n.sharedActionTryAgain,
      title: l10n.chatsChatMessageListTitleMessagesUnavailable,
      message: l10n.chatsChatMessageListMessageUnableToLoadMessages,
      icon: CatchIcons.chat,
      onRetry: onRetry,
    );
  }
}

bool _sameMessageDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
