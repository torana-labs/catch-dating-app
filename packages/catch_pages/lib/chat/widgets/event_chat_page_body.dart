import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/widgets/chat_input.dart';
import 'package:catch_pages/chat/widgets/event_chat_message_tile.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The group chat's body: the room's messages with replies and reactions,
/// or the step that stands before them (join, review your event profile, the
/// room not open yet), and the composer while the room takes messages.
class EventChatPageBody extends StatelessWidget {
  const EventChatPageBody({
    super.key,
    required this.state,
    required this.draft,
    required this.scrollController,
    required this.now,
    required this.replyId,
    required this.reactionId,
    this.announcement = false,
    this.onAnnouncementChanged,
    required this.onSend,
    required this.onLoadEarlier,
    required this.onAction,
    required this.onReviewProfile,
    required this.onReply,
    required this.onShowReactions,
    required this.onReaction,
    this.onViewProfile,
    this.onMessageAction,
  });
  final EventChatState state;
  final TextEditingController draft;
  final CatchMessageListController scrollController;
  final DateTime now;
  final String? replyId, reactionId;
  final bool announcement;
  final ValueChanged<bool>? onAnnouncementChanged;
  final VoidCallback onSend, onLoadEarlier;
  final ValueChanged<String>? onViewProfile;
  final void Function(EventChatMessage, EventChatSafetyAction)? onMessageAction;
  final ValueChanged<EventChatAction> onAction;
  final VoidCallback? onReviewProfile;
  final ValueChanged<String?> onReply, onShowReactions;
  final void Function(EventChatMessage, EventChatReaction?) onReaction;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final access = state.access;
    final reply = state.messages
        .where((m) => m.messageId == replyId && m.available)
        .firstOrNull;
    final reacting = state.messages
        .where((m) => m.messageId == reactionId && m.available)
        .firstOrNull;
    final typing = state.typingAt(now).map((p) => p.displayName).join(', ');
    if (!access.canReadMessages || !state.active) {
      final busy = state.busy
          ? CatchButtonStatus.loading
          : CatchButtonStatus.idle;
      return CatchPane(
        child: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          child: CatchStack(
            gap: CatchStackGap.g24,
            children: [
              CatchStack(
                gap: CatchStackGap.g8,
                children: [
                  CatchText(
                    access.membershipUnavailable
                        ? l.eventChatMembershipRemoved
                        : !access.isRoomOpen
                        ? l.eventChatNotOpen
                        : l.eventChatJoinTitle,
                    variant: CatchTextVariant.pageTitle,
                  ),
                  CatchText(
                    !access.isRoomOpen
                        ? access.canManage
                              ? l.eventChatHostSetup
                              : l.eventChatGuestWaiting
                        : l.eventChatJoinDisclosure,
                    tone: CatchTextTone.secondary,
                  ),
                ],
              ),
              if (access.canManage &&
                  !access.isRoomOpen &&
                  access.roomStatus != 'archived')
                CatchButton(
                  label: l.eventChatOpen,
                  fullWidth: true,
                  status: busy,
                  onPressed: state.busy
                      ? null
                      : () => onAction(EventChatAction.open),
                ),
              if (access.profileClaimRequired)
                CatchNotice.inline(
                  key: const ValueKey<String>('event-chat-profile-required'),
                  title: l.eventChatProfileRequired,
                  body: onReviewProfile == null
                      ? l.eventChatProfileHostHelp
                      : l.eventChatProfileHelp,
                  tone: CatchNoticeTone.neutral,
                  icon: CatchIcons.person,
                  action: onReviewProfile == null
                      ? null
                      : CatchNoticeAction(
                          label: l.eventChatReviewProfile,
                          onPressed: onReviewProfile!,
                        ),
                )
              else if (access.canJoin)
                CatchButton(
                  label: l.eventChatJoin,
                  fullWidth: true,
                  status: busy,
                  onPressed: state.busy
                      ? null
                      : () => onAction(EventChatAction.join),
                ),
            ],
          ),
        ),
      );
    }
    final format = CatchFormat.games;
    final composerNote = !access.canPostMessages
        ? access.announcementsOnly
              ? l.eventChatAnnouncementsReadOnly
              : l.eventChatReadOnly
        : replyId != null && reply == null
        ? l.eventChatUnavailable
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: state.messages.isEmpty
              ? CatchPane(
                  child: CatchPageBody.screen(
                    body: CatchEmptyState.because(
                      CatchEmptyReason.fillsItself(
                        title: l.emptyANewEventGroupTitle,
                        message: l.emptyANewEventGroupBody,
                      ),
                      icon: CatchIcons.chat,
                    ),
                    children: const [],
                  ),
                )
              // The state keeps the newest message first.
              : CatchMessageList<EventChatMessage>(
                  controller: scrollController,
                  messages: state.messages.reversed.toList(growable: false),
                  header: state.nextBeforeSequence == null
                      ? null
                      : CatchButton(
                          label: l.eventChatEarlier,
                          variant: CatchButtonVariant.quiet,
                          size: CatchButtonSize.sm,
                          onPressed: state.busy ? null : onLoadEarlier,
                        ),
                  itemBuilder: (context, message, older, newer) {
                    final mine = message.senderUid == state.uid;
                    return EventChatMessageTile(
                      key: ValueKey(message.messageId),
                      message: message,
                      isMe: mine,
                      format: format,
                      continued:
                          older != null &&
                          older.available &&
                          older.senderUid == message.senderUid &&
                          older.kind == message.kind,
                      enabled: state.canSend,
                      safetyEnabled:
                          state.active && access.canReadMessages && !state.busy,
                      onReport: onMessageAction != null && !mine
                          ? () => onMessageAction!(
                              message,
                              EventChatSafetyAction.report,
                            )
                          : null,
                      onBlock: onMessageAction != null && !mine
                          ? () => onMessageAction!(
                              message,
                              EventChatSafetyAction.block,
                            )
                          : null,
                      onRemove:
                          onMessageAction != null && (mine || access.canManage)
                          ? () => onMessageAction!(
                              message,
                              EventChatSafetyAction.remove,
                            )
                          : null,
                      onReply: () => onReply(message.messageId),
                      onViewProfile:
                          message.senderUid == null || onViewProfile == null
                          ? null
                          : () => onViewProfile!(message.senderUid!),
                      onReact: () => onShowReactions(message.messageId),
                      onReaction: (reaction) => onReaction(message, reaction),
                    );
                  },
                ),
        ),
        if (typing.isNotEmpty)
          CatchPageBody(
            padding: CatchInsets.pageHorizontal,
            child: CatchText(
              l.eventChatTyping(names: typing),
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
          ),
        if (reacting != null && state.canSend)
          EventChatReactionSection(
            selected: reacting.myReaction,
            onClose: () => onShowReactions(null),
            onSelected: (reaction) => onReaction(reacting, reaction),
          ),
        if (replyId != null && reacting == null && state.canSend)
          CatchPageBody(
            padding: CatchInsets.pageHorizontal,
            child: CatchSection(
              dividers: CatchSectionPlacement.none,
              children: [
                CatchIndexRow(
                  key: const ValueKey<String>('event-chat-reply-preview'),
                  title: reply == null
                      ? l.eventChatUnavailable
                      : l.eventChatReplyingTo(name: reply.senderName ?? ''),
                  subtitle: reply?.text,
                  density: CatchIndexRowSize.compact,
                  end: CatchRowEnd.control(
                    CatchIconAction.icon(
                      icon: CatchIcons.close,
                      tooltip: l.eventChatClearReply,
                      variant: CatchIconActionVariant.plain,
                      onPressed: () => onReply(null),
                    ),
                  ),
                  onTap: null,
                ),
              ],
            ),
          ),
        if (reacting == null &&
            access.canPostMessages &&
            access.canManage &&
            access.roomStatus == 'open')
          CatchPageBody(
            padding: CatchInsets.pageHorizontal,
            child: CatchFieldLanes.single(
              child: CatchField.toggle(
                copy: catchFieldCopy(l),
                title: l.eventChatAnnouncement,
                value: announcement,
                contractExemption:
                    'The callable validates announcement authority and mode.',
                onChanged: onAnnouncementChanged,
              ),
            ),
          ),
        if (reacting == null)
          ChatInput(
            controller: draft,
            sending: state.busy,
            showImageButton: false,
            contract: CatchContractConstraints
                .sendEventChatMessageCallablePayloadText,
            disabledReason: composerNote,
            onSend: onSend,
          ),
      ],
    );
  }
}
