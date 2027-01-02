import 'package:catch_audience/domain/crm/host_contact_message.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/chat/widgets/chat_loading_body.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Whether a conversation fills its own screen (the top bar carries the
/// person) or sits in a pane beside Messages (a pane header does).
enum HostConversationPresentation { screen, pane }

/// One person's conversation, Catch and WhatsApp together: what it is
/// about, the transcript with each message's channel, the notes on what
/// the transcript covers, older Catch messages, where a reply goes and the
/// composer. A program scope shows only why no conversation can be
/// shown there.
class HostConversationBody extends StatelessWidget {
  const HostConversationBody({
    super.key,
    required this.state,
    required this.composer,
    required this.scroll,
    required this.onBack,
    required this.onSend,
    required this.onSendPhoto,
    required this.onLoadOlder,
    required this.onRetry,
    this.presentation = HostConversationPresentation.screen,
    this.replyRoute,
    this.sending = false,
    this.sendingPhoto = false,
    this.failures = const [],
    this.menu,
  });

  final HostConversationState state;

  /// The draft reply.
  final TextEditingController composer;

  /// The transcript, newest at the bottom; read markers follow it.
  final CatchMessageListController scroll;
  final HostConversationPresentation presentation;

  /// Where a reply goes; null while no route can take one.
  final HostConversationRoute? replyRoute;

  /// A reply is on its way.
  final bool sending;

  /// A photo is on its way.
  final bool sendingPhoto;

  /// What did not go through, each until its next try.
  final List<Object> failures;
  final VoidCallback onBack;
  final ValueChanged<String> onSend;
  final VoidCallback onSendPhoto;
  final VoidCallback onLoadOlder;
  final VoidCallback onRetry;

  /// The person actions, in the pane header.
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final person = state.person;
    final header = presentation == HostConversationPresentation.pane
        ? CatchPaneHeader(
            title: person?.displayName ?? hostConversationTitle(l10n, state),
            kicker: person == null ? null : hostConversationKicker(l10n, state),
            back: CatchTopBarBack(
              label: l10n.hostPeopleBack,
              onPressed: onBack,
            ),
            actions: [?menu],
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null) CatchPageBody(child: header),
        Expanded(
          child: switch (state.status) {
            HostConversationStatus.loading => const ChatLoadingBody(),
            HostConversationStatus.ready => HostConversationThreadSection(
              state: state,
              composer: composer,
              scroll: scroll,
              replyRoute: replyRoute,
              sending: sending,
              sendingPhoto: sendingPhoto,
              failures: failures,
              onSend: onSend,
              onSendPhoto: onSendPhoto,
              onLoadOlder: onLoadOlder,
              onRetry: onRetry,
            ),
            _ => CatchPane(
              child: CatchDataBody<void>(
                data: switch (state.status) {
                  HostConversationStatus.error => CatchData.failed(
                    CatchErrorState(
                      title: l10n.hostPeopleMessagesErrorTitle,
                      message: l10n.hostPeopleMessagesErrorBody,
                      retryLabel: l10n.hostPeopleRetry,
                      onRetry: onRetry,
                    ),
                  ),
                  HostConversationStatus.program => CatchData.empty(
                    CatchEmptyState(
                      icon: CatchIcons.chat,
                      title: l10n.hostInboxProgramPurposeUnresolvedTitle,
                      message: l10n.hostInboxProgramPurposeUnresolvedBody,
                    ),
                  ),
                  _ => CatchData.empty(
                    CatchEmptyState(
                      icon: CatchIcons.chat,
                      title: l10n.hostInboxSelectionUnavailable,
                    ),
                  ),
                },
                sample: null,
                sectionsBuilder: (_) => const [],
              ),
            ),
          },
        ),
      ],
    );
  }
}

/// The person's name, or the screen's title before there is a person: a
/// program's title (or why it has none), else New message.
String hostConversationTitle(
  AppLocalizations l10n,
  HostConversationState state,
) =>
    state.person?.displayName ??
    (state.scope?.isProgram ?? false
        ? state.programTitle ?? l10n.hostInboxProgramPurposeUnresolvedTitle
        : l10n.hostInboxNewMessage);

/// What the conversation is about: the event, or General inquiries.
String hostConversationKicker(
  AppLocalizations l10n,
  HostConversationState state,
) => state.eventTitle ?? l10n.hostsHostInboxScreenVisiblecopyGeneralInquiries;

/// A channel's name: "Catch" or "WhatsApp".
String hostConversationChannelLabel(
  AppLocalizations l10n,
  HostConversationChannel channel,
) => switch (channel) {
  HostConversationChannel.catchApp => l10n.hostInboxCatchChannel,
  HostConversationChannel.whatsapp => l10n.hostInboxWhatsappReplyChannel,
};

/// A route's name: the channel, and the date when there are two of it.
String hostConversationRouteLabel(
  BuildContext context,
  HostConversationRoute route,
) {
  final channel = hostConversationChannelLabel(context.l10n, route.channel);
  final date = route.date;
  return date == null
      ? channel
      : '$channel · ${MaterialLocalizations.of(context).formatCompactDate(date)}';
}

/// The ready conversation: the transcript (newest at the bottom, with the
/// coverage notes and the row for older messages above the oldest one), where
/// a reply goes, what did not go through and the composer.
class HostConversationThreadSection extends StatelessWidget {
  const HostConversationThreadSection({
    super.key,
    required this.state,
    required this.composer,
    required this.scroll,
    required this.replyRoute,
    this.sending = false,
    this.sendingPhoto = false,
    this.failures = const [],
    required this.onSend,
    required this.onSendPhoto,
    required this.onLoadOlder,
    required this.onRetry,
  });

  final HostConversationState state;
  final TextEditingController composer;
  final CatchMessageListController scroll;
  final HostConversationRoute? replyRoute;
  final bool sending;
  final bool sendingPhoto;
  final List<Object> failures;
  final ValueChanged<String> onSend;
  final VoidCallback onSendPhoto;
  final VoidCallback onLoadOlder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messages = state.messages;
    final route = replyRoute;
    final olderFailed = state.older.any((older) => older.failed);
    final notes = CatchStack(
      key: const ValueKey<String>('host-conversation-notes'),
      children: [
        CatchText(
          l10n.hostInboxHistoryCoverage,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
        ),
        if (state.sharedScope)
          CatchText(
            l10n.hostInboxSharedThreadHistory,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (state.partial)
          CatchNotice.inline(
            key: const ValueKey<String>('host-conversation-partial'),
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.warning,
            body: l10n.hostInboxPartialSources,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.sharedActionTryAgain,
                onPressed: onRetry,
              ),
            ],
          ),
        if (state.older.isNotEmpty)
          CatchSection(
            more: CatchSectionMore(
              key: const ValueKey<String>('host-conversation-older'),
              label: olderFailed
                  ? l10n.sharedActionTryAgain
                  : l10n.hostInboxOlderMessages,
              error: olderFailed ? l10n.hostInboxOlderError : null,
              status: state.older.any((older) => older.loading)
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: onLoadOlder,
            ),
            children: const [],
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CatchMessageList<HostConversationMessage>(
            storageKey: PageStorageKey<String>(
              'host-conversation-${state.person?.key}-'
              '${state.scope?.eventId ?? 'general'}',
            ),
            controller: scroll,
            messages: messages,
            header: notes,
            itemBuilder: (context, message, older, newer) =>
                message.received != null
                ? HostReceivedMessageBubble(
                    key: ValueKey<String>(message.id),
                    message: message.received!,
                  )
                : HostConversationMessageBubble(
                    key: ValueKey<String>(message.id),
                    message: message,
                    name: state.person?.displayName ?? '',
                    photoUrl: state.person?.photoUrl,
                    continued:
                        older != null &&
                        older.received == null &&
                        older.mine == message.mine &&
                        older.channel == message.channel,
                  ),
          ),
        ),
        CatchPageBody(
          padding: CatchInsets.pageHorizontal.copyWith(bottom: CatchSpacing.s2),
          child: CatchStack(
            children: [
              CatchText(
                route == null
                    ? l10n.hostInboxRouteUnavailable
                    : l10n.hostInboxReplyVia(
                        channel: hostConversationRouteLabel(context, route),
                      ),
                key: const ValueKey<String>('host-conversation-route'),
                variant: CatchTextVariant.bodyMeta,
                tone: CatchTextTone.secondary,
              ),
              // A reply and a photo that failed alike are said once.
              for (final failure in {
                for (final failure in failures)
                  appErrorMessage(
                    failure,
                    l10n: l10n,
                    context: AppErrorContext.chat,
                  ): failure,
              }.values)
                CatchLocalizedErrorBanner(
                  failure,
                  context: AppErrorContext.chat,
                ),
            ],
          ),
        ),
        CatchComposerInput(
          key: const ValueKey<String>('host-conversation-composer'),
          controller: composer,
          placeholder: l10n.chatsChatInputBarPlaceholderMessage,
          sendLabel: l10n.chatsChatInputBarMessageSendMessage,
          onSend: route == null ? null : onSend,
          status: sending
              ? CatchComposerInputStatus.sending
              : CatchComposerInputStatus.ready,
          leading: state.photoRoute != null
              ? CatchIconAction(
                  key: const ValueKey<String>('host-conversation-photo'),
                  tooltip: l10n.chatsChatInputBarMessageSendAnImage,
                  variant: CatchIconActionVariant.plain,
                  onPressed: onSendPhoto,
                  child: sendingPhoto
                      ? const CatchLoadingIndicator()
                      : CatchIcon(CatchIcons.addPhoto),
                )
              : null,
        ),
      ],
    );
  }
}

/// One message: the channel it came on over the bubble, then the bubble
/// (with its photo under it).
class HostConversationMessageBubble extends StatelessWidget {
  const HostConversationMessageBubble({
    super.key,
    required this.message,
    required this.name,
    this.photoUrl,
    this.continued = false,
  });

  final HostConversationMessage message;

  /// The guest, for the avatar beside their messages.
  final String name;
  final String? photoUrl;

  /// The message before it came from the same side on the same channel.
  final bool continued;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sentAt = message.sentAt;
    final imageUrl = message.imageUrl;
    final channel = hostConversationChannelLabel(l10n, message.channel);
    return CatchChatBubble(
      text: message.text,
      variant: message.mine
          ? CatchChatBubbleVariant.mine
          : CatchChatBubbleVariant.theirs,
      time: sentAt == null
          ? l10n.chatsMessageBubbleVisiblecopySending
          : '$channel · ${AppTimeFormatters.time(sentAt)}',
      status: message.mine && sentAt == null
          ? CatchChatBubbleStatus.sending
          : null,
      continued: continued,
      leading: message.mine
          ? null
          : CatchAvatar.system(
              size: CatchAvatarSize.sm,
              name: name,
              imageUrl: photoUrl,
            ),
      footer: imageUrl == null ? null : CatchNetworkImage(imageUrl, aspect: 1),
    );
  }
}

/// A message this guest was sent that nobody typed into their conversation:
/// one sent to a group, or one a rule sent. An outline with a line above
/// saying which, or a plain line when its words were not kept.
class HostReceivedMessageBubble extends StatelessWidget {
  const HostReceivedMessageBubble({super.key, required this.message});

  final HostContactMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sentAs = hostReceivedMessageLabel(l10n, message);
    final time = [
      hostConversationChannelLabel(l10n, switch (message.channel) {
        HostContactMessageChannel.app => HostConversationChannel.catchApp,
        HostContactMessageChannel.whatsapp => HostConversationChannel.whatsapp,
      }),
      AppTimeFormatters.time(message.sentAt),
    ].join(' · ');
    final problem = switch (message.delivery) {
      HostContactMessageDelivery.sent => null,
      HostContactMessageDelivery.failed => l10n.hostMessagesNotDelivered,
      HostContactMessageDelivery.unconfirmed =>
        l10n.hostMessagesDeliveryUnconfirmed,
    };
    final text = message.text;
    if (text == null) {
      return CatchChatBubble(
        text: '$sentAs\n${[time, ?problem].join(' · ')}',
        variant: CatchChatBubbleVariant.system,
      );
    }
    return CatchChatBubble(
      text: text,
      variant: CatchChatBubbleVariant.mine,
      outlined: true,
      label: sentAs,
      time: time,
      footer: problem == null
          ? null
          : CatchText(
              problem,
              variant: CatchTextVariant.bodyMeta,
              tone: message.delivery == HostContactMessageDelivery.failed
                  ? CatchTextTone.danger
                  : CatchTextTone.secondary,
              align: TextAlign.end,
            ),
    );
  }
}

/// Who a received message went to, or the rule that sent it: "Supper · Sent
/// to all 28 guests", "January list · Sent to 40 people", "Automatic · Day
/// before".
String hostReceivedMessageLabel(
  AppLocalizations l10n,
  HostContactMessage message,
) {
  final count = message.recipientCount;
  final sentTo = switch (message.kind) {
    HostContactMessageKind.automatic => l10n.hostMessagesAutomatic(
      rule: message.name ?? '',
    ),
    HostContactMessageKind.followerUpdate => l10n.hostMessagesSentToFollowers,
    HostContactMessageKind.eventUpdate =>
      count == null ? null : l10n.hostMessagesSentToAll(count: count),
    HostContactMessageKind.campaign =>
      count == null ? null : l10n.hostMessagesGroupSentTo(count: count),
  };
  return [
    if (message.kind != HostContactMessageKind.automatic) ?message.name,
    ?sentTo,
  ].join(' · ');
}
