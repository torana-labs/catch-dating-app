import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef ChatThreadSelectedCallback = void Function(ChatThreadPreview preview);
typedef ChatPreviewTextBuilder = String Function(ChatThreadPreview preview);
typedef ChatTimestampTextBuilder = String Function(ChatThreadPreview preview);

/// The "People you met" rows of Chats: the person's photo, name and last
/// message, the time it came, and an unread count or "New" for a connection
/// nobody has written to yet.
class ChatConversationsList extends StatelessWidget {
  const ChatConversationsList({
    super.key,
    required this.matches,
    required this.onThreadSelected,
    this.title,
    this.note,
    this.previewTextFor,
    this.timestampTextFor,
    this.selectedMatchId,
    this.now,
  });

  final List<ChatThreadPreview> matches;
  final ChatThreadSelectedCallback onThreadSelected;

  /// The section heading and the note beside it ("3").
  final String? title, note;

  final ChatPreviewTextBuilder? previewTextFor;
  final ChatTimestampTextBuilder? timestampTextFor;
  final String? selectedMatchId;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // The page says why there is nobody; an empty list draws nothing.
    final people = CatchFilled.of(matches);
    if (people == null) return const SizedBox.shrink();
    return CatchSection(
      key: const ValueKey<String>('chats-people'),
      title: title,
      note: note,
      children: [
        for (final preview in people)
          CatchIndexRow(
            key: ValueKey<String>(preview.matchId),
            leading: CatchAvatar.system(
              size: CatchAvatarSize.md,
              name: preview.displayName,
              imageUrl: preview.photoUrl,
            ),
            title: preview.displayName,
            subtitle: previewTextFor?.call(preview) ?? preview.previewText,
            badge: preview.unreadCount > 0
                ? CatchIndexRowBadge(
                    label: '${preview.unreadCount}',
                    tone: CatchBadgeTone.brand,
                    emphasis: CatchBadgeEmphasis.solid,
                  )
                : !preview.hasConversation
                ? CatchIndexRowBadge(label: l.chatsNewBadge)
                : null,
            emphasis: preview.unreadCount > 0
                ? CatchIndexRowEmphasis.unread
                : CatchIndexRowEmphasis.regular,
            semanticLabel: preview.unreadCount > 0
                ? '${preview.displayName}, '
                      '${l.coreCatchPersonRowLabelLabelUnreadChats(label: preview.unreadCount)}'
                : null,
            selected: preview.matchId == selectedMatchId,
            onTap: () => onThreadSelected(preview),
            end: CatchRowEnd.value(
              timestampTextFor?.call(preview) ??
                  AppTimeFormatters.chatTimestamp(preview.timestamp, now: now),
            ),
          ),
      ],
    );
  }
}
