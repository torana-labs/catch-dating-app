import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One message in a one-to-one chat: the system ChatMessage, the viewer's
/// own on the end, the other person's on the start, with the time on its
/// last line. A message still on its way reads "Sending" and shows the
/// pending mark. A photo sits under the text.
///
/// [isFirstInGroup] false tucks the bubble under the one before it from the
/// same sender. The other person's [otherName] and [otherPhotoUrl] draw
/// their avatar beside the first of their run. Public for Widgetbook.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.text,
    required this.isMe,
    required this.sentAt,
    this.imageUrl,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.otherName = '',
    this.otherPhotoUrl,
  });

  final String text;
  final bool isMe;
  final DateTime? sentAt;
  final String? imageUrl;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final String otherName;
  final String? otherPhotoUrl;

  @override
  Widget build(BuildContext context) {
    final sentAt = this.sentAt;
    final imageUrl = this.imageUrl;
    return CatchChatBubble(
      text: text,
      variant: isMe
          ? CatchChatBubbleVariant.mine
          : CatchChatBubbleVariant.theirs,
      time: sentAt == null
          ? context.l10n.chatsMessageBubbleVisiblecopySending
          : AppTimeFormatters.time(sentAt),
      status: isMe && sentAt == null ? CatchChatBubbleStatus.sending : null,
      continued: !isFirstInGroup,
      leading: isMe
          ? null
          : CatchAvatar.system(
              size: CatchAvatarSize.sm,
              name: otherName,
              imageUrl: otherPhotoUrl,
            ),
      footer: imageUrl == null
          ? null
          : CatchNetworkImage(
              imageUrl,
              aspect: CatchAspectRatio.standardPhoto,
              corner: CatchNetworkImageSize.md,
            ),
    );
  }
}
