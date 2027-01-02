import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One conversation in a list of them, in both apps: the person's avatar and
/// name, a badge (Tonight, New) or how many messages are unread, the last
/// message and its time. It is bold while it waits on the reader, and marked
/// while it is open beside the list.
class MessagingThreadRow extends StatelessWidget {
  const MessagingThreadRow({
    super.key,
    required this.name,
    required this.preview,
    required this.time,
    required this.onTap,
    this.photoUrl,
    this.badge,
    this.unread = false,
    this.unreadCount = 0,
    this.semanticLabel,
    this.selected = false,
  });

  final String name;
  final String preview;
  final String time;
  final VoidCallback? onTap;
  final String? photoUrl;

  /// What the conversation is about, as a neutral badge.
  final String? badge;

  /// The last message is the other person's and waits on the reader.
  final bool unread;

  /// How many messages wait, where that is known; they stand in the badge.
  final int unreadCount;

  /// What a screen reader says in place of the name.
  final String? semanticLabel;

  /// The conversation is open beside the list.
  final bool selected;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: name,
    subtitle: preview,
    end: CatchRowEnd.value(time),
    leading: CatchAvatar.system(
      size: CatchAvatarSize.md,
      name: name,
      imageUrl: photoUrl,
    ),
    semanticLabel: semanticLabel,
    badge: unreadCount > 0
        ? CatchIndexRowBadge(
            label: '$unreadCount',
            emphasis: CatchBadgeEmphasis.solid,
          )
        : badge == null
        ? null
        : CatchIndexRowBadge(label: badge!),
    emphasis: unread || unreadCount > 0
        ? CatchIndexRowEmphasis.unread
        : CatchIndexRowEmphasis.regular,
    density: CatchIndexRowSize.compact,
    selected: selected,
    onTap: onTap,
  );
}
