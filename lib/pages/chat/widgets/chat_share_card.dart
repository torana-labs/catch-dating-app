import 'dart:math' as math;

import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/messaging/domain/chat_message.dart';
import 'package:catch_dating_app/pages/chat/widgets/chat_event_context_copy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> showChatShareCardSheet(
  BuildContext context, {
  required List<ChatMessage> messages,
  required String currentUid,
  required Event? event,
  required ExternalShareController share,
}) {
  return showCatchBottomSheet<void>(
    context: context,
    builder: (_) => CatchExternalShareSheet(
      media: ChatShareCard(
        messages: messages,
        currentUid: currentUid,
        event: event,
      ),
      share: share,
      fileName: context.l10n.chatsChatShareCardVisiblecopyCatchChatCardPng,
      buttonLabel: context.l10n.chatsChatShareCardVisiblecopyShareCard,
      footnote:
          context.l10n.chatsChatShareCardVisiblecopyNamesPhotosAndTimestamps,
      subject: context.l10n.chatsChatShareCardVisiblecopyCatchChatCard,
      text: context.l10n.chatsChatShareCardTextSharedFromCatch,
      // ignore: avoid_redundant_argument_values
      maxWidth: CatchLayout.chatShareCardWidth,
      // ignore: avoid_redundant_argument_values
      pixelRatio: CatchLayout.chatShareCardPixelRatio,
    ),
  );
}

bool hasShareableChatMessages(List<ChatMessage> messages) {
  return messages.any((message) => _shareableText(message).isNotEmpty);
}

/// The picture a person can share of their chat: how they met, the latest
/// messages as plain bubbles with no names, photos or times, and the brand
/// line. Public for Widgetbook.
class ChatShareCard extends StatelessWidget {
  const ChatShareCard({
    super.key,
    required this.messages,
    required this.currentUid,
    required this.event,
  });

  final List<ChatMessage> messages;
  final String currentUid;
  final Event? event;

  @override
  Widget build(BuildContext context) {
    final cardMessages = _visibleShareMessages(messages);
    final stamp = chatContextStampFor(event);
    // The card keeps the share image's shape: the header at the top, the
    // attribution at the foot and the bubbles between.
    return AspectRatio(
      aspectRatio: CatchLayout.chatShareCardAspectRatio,
      child: CatchSurface(
        block: CatchSurfaceBlock.floating,
        padding: CatchSurfacePadding.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CatchStack(
              key: const ValueKey<String>('chat-share-card-header'),
              gap: CatchStackGap.g2,
              children: [
                CatchText(
                  stamp,
                  variant: CatchTextVariant.labelKicker,
                  tone: CatchTextTone.secondary,
                  maxLines: 1,
                ),
                CatchText(
                  chatShareCardTitleFor(event),
                  variant: CatchTextVariant.titleRow,
                  maxLines: 1,
                ),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (var i = 0; i < cardMessages.length; i++)
                    CatchChatBubble(
                      text: cardMessages[i].text,
                      variant: cardMessages[i].senderId == currentUid
                          ? CatchChatBubbleVariant.mine
                          : CatchChatBubbleVariant.theirs,
                      continued:
                          i > 0 &&
                          cardMessages[i - 1].senderId ==
                              cardMessages[i].senderId,
                    ),
                ],
              ),
            ),
            CatchAttributionRow(brandLabel: Brand.name, trailing: stamp),
          ],
        ),
      ),
    );
  }
}

List<ChatMessage> _visibleShareMessages(List<ChatMessage> messages) {
  final textMessages = messages
      .where((message) => _shareableText(message).isNotEmpty)
      .map(
        (message) => ChatMessage(
          id: message.id,
          senderId: message.senderId,
          text: _shareableText(message),
        ),
      )
      .toList();
  final start = math.max(
    0,
    textMessages.length - CatchLayout.chatShareCardMaxMessages,
  );
  return textMessages.sublist(start);
}

String _shareableText(ChatMessage message) => message.text.trim();
