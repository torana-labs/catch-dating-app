import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What a person can do with one group message.
enum EventChatMessageAction { reply, viewProfile, report, block, remove }

/// One message in an event's group chat: the system ChatMessage. The
/// viewer's own sit on the end; everyone else's carry their name and avatar
/// over the first of a run; a host announcement takes the event colour
/// across the width. Under the bubble sit the message it answers, its
/// reactions and the menu of what the viewer may do with it.
class EventChatMessageTile extends StatelessWidget {
  const EventChatMessageTile({
    super.key,
    required this.message,
    required this.isMe,
    required this.enabled,
    this.safetyEnabled = false,
    this.continued = false,
    this.format = CatchFormat.games,
    required this.onReply,
    required this.onReact,
    required this.onReaction,
    this.onViewProfile,
    this.onReport,
    this.onBlock,
    this.onRemove,
  });
  final EventChatMessage message;
  final bool isMe, enabled;
  final bool safetyEnabled;

  /// The message before it came from the same sender.
  final bool continued;

  /// The event's format, for a host announcement's colour.
  final CatchFormat format;
  final VoidCallback onReply, onReact;
  final VoidCallback? onViewProfile, onReport, onBlock, onRemove;
  final ValueChanged<EventChatReaction?> onReaction;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final announcement = message.available && message.kind == 'announcement';
    final reply = message.reply;
    final reactions = [
      for (final reaction in EventChatReaction.values)
        if (message.available && (message.reactionCounts[reaction] ?? 0) > 0)
          reaction,
    ];
    final actions = <CatchActionMenuItem<EventChatMessageAction>>[
      if (enabled) ...[
        CatchActionMenuItem(
          value: EventChatMessageAction.reply,
          label: l.eventChatReply,
        ),
      ],
      if (onViewProfile != null && (enabled || safetyEnabled))
        CatchActionMenuItem(
          value: EventChatMessageAction.viewProfile,
          label: l.eventProfileView,
        ),
      if (onReport != null)
        CatchActionMenuItem(
          value: EventChatMessageAction.report,
          label: l.eventChatReport,
        ),
      if (onBlock != null)
        CatchActionMenuItem(
          value: EventChatMessageAction.block,
          label: l.eventChatBlock,
        ),
      if (onRemove != null)
        CatchActionMenuItem(
          value: EventChatMessageAction.remove,
          label: l.eventChatRemove,
          isDestructive: true,
        ),
    ];
    final footer = <Widget>[
      if (reply != null)
        CatchText(
          reply.available
              ? l.eventChatReplyQuote(
                  name: reply.senderName ?? '',
                  text: reply.text ?? '',
                )
              : l.eventChatUnavailable,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
          maxLines: 2,
        ),
      if (reactions.isNotEmpty || (message.available && actions.isNotEmpty))
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g4,
          align: CatchStackAlign.center,
          wrap: true,
          children: [
            for (final reaction in reactions)
              CatchChip.choice(
                key: ValueKey<String>(
                  'event-chat-reaction-${message.messageId}-${reaction.name}',
                ),
                label: '${reaction.emoji} ${message.reactionCounts[reaction]}',
                semanticsLabel: eventChatReactionLabel(context, reaction),
                selected: message.myReaction == reaction,
                mode: CatchChipMode.single,
                size: CatchChipSize.sm,
                onPressed: enabled
                    ? () => onReaction(
                        message.myReaction == reaction ? null : reaction,
                      )
                    : null,
              ),
            // React sits beside the reactions it adds to, so the menu keeps
            // the safety actions (report, block, remove) within five.
            if (enabled && message.available)
              CatchIconAction(
                key: ValueKey<String>('event-chat-react-${message.messageId}'),
                variant: CatchIconActionVariant.plain,
                tooltip: l.eventChatReact,
                onPressed: onReact,
                child: CatchIcon(CatchIcons.celebrate, size: CatchIconSize.md),
              ),
            if (message.available && actions.isNotEmpty)
              CatchActionMenu<EventChatMessageAction>(
                key: ValueKey<String>(
                  'event-chat-message-actions-${message.messageId}',
                ),
                variant: CatchIconActionVariant.plain,
                tooltip: l.eventChatMessageActions,
                enabled: enabled || safetyEnabled,
                items: actions,
                onSelected: (action) => switch (action) {
                  EventChatMessageAction.reply => onReply(),
                  EventChatMessageAction.viewProfile => onViewProfile?.call(),
                  EventChatMessageAction.report => onReport?.call(),
                  EventChatMessageAction.block => onBlock?.call(),
                  EventChatMessageAction.remove => onRemove?.call(),
                },
              ),
          ],
        ),
    ];
    return CatchChatBubble(
      text: message.available ? message.text ?? '' : l.eventChatUnavailable,
      variant: !message.available
          ? CatchChatBubbleVariant.system
          : isMe
          ? CatchChatBubbleVariant.mine
          : announcement
          ? CatchChatBubbleVariant.host
          : CatchChatBubbleVariant.theirs,
      time: AppTimeFormatters.time(message.sentAt.toLocal()),
      continued: continued,
      format: format,
      author: isMe || !message.available
          ? null
          : CatchChatAuthor(
              name: message.senderName ?? '',
              note: announcement ? l.eventChatAnnouncement : null,
            ),
      // The host's own says so too: it was not an ordinary message.
      label: announcement && isMe ? l.eventChatAnnouncement : null,
      footer: footer.isEmpty
          ? null
          : CatchStack(
              gap: CatchStackGap.g4,
              align: isMe ? CatchStackAlign.end : CatchStackAlign.start,
              children: footer,
            ),
    );
  }
}

String eventChatReactionLabel(
  BuildContext context,
  EventChatReaction reaction,
) => switch (reaction) {
  EventChatReaction.like => context.l10n.eventChatReactionLike,
  EventChatReaction.love => context.l10n.eventChatReactionLove,
  EventChatReaction.laugh => context.l10n.eventChatReactionLaugh,
  EventChatReaction.wow => context.l10n.eventChatReactionWow,
  EventChatReaction.sad => context.l10n.eventChatReactionSad,
  EventChatReaction.thanks => context.l10n.eventChatReactionThanks,
};

/// The reaction picker over the composer: every reaction as a chip, the
/// viewer's own selected; picking it again takes it back.
class EventChatReactionSection extends StatelessWidget {
  const EventChatReactionSection({
    super.key,
    required this.onSelected,
    required this.onClose,
    required this.selected,
  });
  final ValueChanged<EventChatReaction?> onSelected;
  final VoidCallback onClose;
  final EventChatReaction? selected;
  @override
  Widget build(BuildContext context) => CatchPageBody(
    padding: CatchInsets.pageHorizontal,
    child: CatchSection(
      title: context.l10n.eventChatReactionsTitle,
      action: CatchSectionAction(
        label: context.l10n.eventChatCloseReactions,
        onPressed: onClose,
      ),
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
            for (final reaction in EventChatReaction.values)
              CatchChip.choice(
                label: reaction.emoji,
                semanticsLabel: eventChatReactionLabel(context, reaction),
                selected: selected == reaction,
                mode: CatchChipMode.single,
                onPressed: () =>
                    onSelected(selected == reaction ? null : reaction),
              ),
          ],
        ),
      ],
    ),
  );
}
