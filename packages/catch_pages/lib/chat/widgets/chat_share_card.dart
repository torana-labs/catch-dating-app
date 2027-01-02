import 'dart:math' as math;

import 'package:catch_events/domain/event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/chat/widgets/chat_event_context_copy.dart';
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

/// The picture a person can share of their chat, in the event's color: how they
/// met, the latest messages as plain bubbles with no names, photos or times,
/// and the brand line. It never names the event, because the other person was
/// there too. Public for Widgetbook.
///
/// It is a drawn picture, not a part of a page, so it keeps its own gaps.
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
    final stamp = chatContextStampFor(context.l10n, event);
    // The card keeps the share image's shape: the header at the top, the
    // attribution at the foot and the bubbles between.
    return AspectRatio(
      aspectRatio: CatchLayout.chatShareCardAspectRatio,
      child: CatchSurface(
        block: CatchSurfaceBlock.spotlight,
        color: _surfaceColor(event),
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
                  maxLines: 1,
                ),
                CatchText(
                  context.l10n.chatShareCardTitle,
                  variant: CatchTextVariant.displaySection,
                  maxLines: 2,
                ),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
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
            const CatchAttributionRow(brandLabel: Brand.name),
          ],
        ),
      ),
    );
  }
}

CatchSurfaceColor _surfaceColor(Event? event) => event == null
    ? CatchSurfaceColor.ink
    : switch (catchFormatForActivity(event.activityKind)) {
        CatchFormat.run => CatchSurfaceColor.run,
        CatchFormat.dinner => CatchSurfaceColor.dinner,
        CatchFormat.games => CatchSurfaceColor.games,
        CatchFormat.courts => CatchSurfaceColor.courts,
        CatchFormat.nightsOut => CatchSurfaceColor.nightsOut,
      };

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
