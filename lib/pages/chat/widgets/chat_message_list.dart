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
  final ScrollController scrollController;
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

    final entries = _buildEntries(messages);
    final lead = header == null ? 0 : 1;
    return ListView.builder(
      controller: scrollController,
      padding: CatchInsets.pageBody,
      itemCount: entries.length + lead,
      itemBuilder: (context, i) {
        if (i < lead) return header;
        final entry = entries[i - lead];
        final date = entry.date;
        if (date != null) {
          return CatchChatBubble(
            key: ValueKey<String>('chat-day-${date.toIso8601String()}'),
            text: AppTimeFormatters.weekdayDayMonth(date),
            variant: CatchChatBubbleVariant.system,
          );
        }

        final messageIndex = entry.messageIndex!;
        final msg = messages[messageIndex];
        final previous = messageIndex == 0 ? null : messages[messageIndex - 1];
        final next = messageIndex == messages.length - 1
            ? null
            : messages[messageIndex + 1];
        return MessageBubble(
          key: ValueKey<String>('chat-message-${msg.id}'),
          text: msg.text,
          isMe: msg.senderId == currentUid,
          sentAt: msg.sentAt,
          imageUrl: msg.imageUrl,
          isFirstInGroup:
              previous?.senderId != msg.senderId ||
              !_sameMessageDay(previous?.sentAt, msg.sentAt),
          isLastInGroup:
              next?.senderId != msg.senderId ||
              !_sameMessageDay(next?.sentAt, msg.sentAt),
          otherName: otherName,
          otherPhotoUrl: otherPhotoUrl,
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

List<_ChatListEntry> _buildEntries(List<ChatMessage> messages) {
  final entries = <_ChatListEntry>[];
  for (var index = 0; index < messages.length; index++) {
    final message = messages[index];
    final sentAt = message.sentAt;
    final previous = index == 0 ? null : messages[index - 1];
    if (sentAt != null && !_sameMessageDay(previous?.sentAt, sentAt)) {
      entries.add(_ChatListEntry.date(sentAt));
    }
    entries.add(_ChatListEntry.message(index));
  }
  return entries;
}

bool _sameMessageDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

class _ChatListEntry {
  const _ChatListEntry.message(this.messageIndex) : date = null;
  const _ChatListEntry.date(this.date) : messageIndex = null;

  final int? messageIndex;
  final DateTime? date;
}
