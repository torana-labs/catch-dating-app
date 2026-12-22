import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everything sent to one audience: its header, the messages with how each
/// landed, newest at the bottom, and Write a message.
///
/// Words the app cannot read are never made up: an announcement is a plain
/// line saying it went out, and a campaign a row that opens its report.
class HostGroupThreadBody extends StatelessWidget {
  const HostGroupThreadBody({
    super.key,
    required this.threads,
    required this.threadId,
    required this.onBack,
    required this.onWrite,
    required this.onCampaign,
    required this.onMore,
    required this.onRetry,
  });

  final HostGroupThreads threads;
  final String threadId;
  final VoidCallback onBack;
  final ValueChanged<HostGroupThread> onWrite;

  /// Opens a campaign's report by its id.
  final ValueChanged<String> onCampaign;

  /// Loads older sends.
  final VoidCallback onMore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final thread = threads.threads
        .where((thread) => thread.id == threadId)
        .firstOrNull;
    final people = thread?.latest.people;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CatchPageBody(
          child: CatchPaneHeader(
            title: thread == null
                ? l10n.hostPeopleViewMessages
                : hostGroupThreadTitle(l10n, thread),
            kicker: people == null
                ? null
                : l10n.hostSendsRecipients(count: people),
            back: CatchTopBarBack(
              label: l10n.hostPeopleBack,
              onPressed: onBack,
            ),
          ),
        ),
        Expanded(
          child: thread == null
              ? CatchPane(
                  child: CatchPageBody(
                    child: _MissingThread(
                      threads: threads,
                      onMore: onMore,
                      onRetry: onRetry,
                    ),
                  ),
                )
              : CatchMessageList<HostGroupMessage>(
                  storageKey: PageStorageKey<String>('host-group-$threadId'),
                  messages: thread.messages,
                  header: threads.more == HostMessagesMore.none
                      ? null
                      : _OlderSendsButton(more: threads.more, onMore: onMore),
                  itemBuilder: (context, message, older, newer) => Column(
                    key: ValueKey<String>('host-group-message-${message.id}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (older == null || !_sameDay(older.at, message.at))
                        CatchChatBubble(
                          text: AppTimeFormatters.weekdayDayMonth(message.at),
                          variant: CatchChatBubbleVariant.system,
                        ),
                      _HostGroupMessageView(
                        message: message,
                        onCampaign: onCampaign,
                      ),
                    ],
                  ),
                ),
        ),
        if (thread != null && thread.canWrite)
          CatchPageBody(
            child: CatchButton(
              key: const ValueKey<String>('host-group-write'),
              label: l10n.hostMessagesGroupWrite,
              fullWidth: true,
              onPressed: () => onWrite(thread),
            ),
          ),
      ],
    );
  }
}

/// The thread is not in the sends loaded so far: still reading, unable to
/// read, or further back.
class _MissingThread extends StatelessWidget {
  const _MissingThread({
    required this.threads,
    required this.onMore,
    required this.onRetry,
  });

  final HostGroupThreads threads;
  final VoidCallback onMore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (threads.loading) return const CatchLoadingIndicator();
    if (threads.failed) {
      return CatchErrorState(
        title: l10n.hostPeopleMessagesErrorTitle,
        message: l10n.hostPeopleMessagesErrorBody,
        retryLabel: l10n.hostPeopleRetry,
        onRetry: onRetry,
        mode: CatchErrorStateMode.inline,
      );
    }
    return CatchStack(
      children: [
        CatchEmptyState(
          icon: CatchIcons.send,
          title: l10n.hostMessagesGroupMissingTitle,
        ),
        if (threads.more != HostMessagesMore.none)
          _OlderSendsButton(more: threads.more, onMore: onMore),
      ],
    );
  }
}

/// Loads older sends: this thread may go further back.
class _OlderSendsButton extends StatelessWidget {
  const _OlderSendsButton({required this.more, required this.onMore});

  final HostMessagesMore more;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => CatchButton(
    key: const ValueKey<String>('host-group-older'),
    label: more == HostMessagesMore.failed
        ? context.l10n.sharedActionTryAgain
        : context.l10n.hostSendsLoadMore,
    variant: CatchButtonVariant.secondary,
    status: more == HostMessagesMore.loading
        ? CatchButtonStatus.loading
        : CatchButtonStatus.idle,
    onPressed: more == HostMessagesMore.loading ? null : onMore,
  );
}

class _HostGroupMessageView extends StatelessWidget {
  const _HostGroupMessageView({
    required this.message,
    required this.onCampaign,
  });

  final HostGroupMessage message;
  final ValueChanged<String> onCampaign;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final landed = hostGroupMessageDelivery(l10n, message);
    if (message.kind == HostGroupMessageKind.campaign) {
      return CatchIndexRow(
        title: hostGroupMessageSummary(l10n, message),
        subtitle: landed,
        icon: CatchIcons.send,
        chevron: true,
        density: CatchIndexRowSize.compact,
        onTap: () => onCampaign(message.id),
      );
    }
    final text = message.text;
    if (text == null) {
      return CatchChatBubble(
        text: '${hostGroupMessageSummary(l10n, message)}\n$landed',
        variant: CatchChatBubbleVariant.system,
      );
    }
    return CatchChatBubble(
      text: text,
      variant: CatchChatBubbleVariant.mine,
      footer: CatchText(
        landed,
        variant: CatchTextVariant.bodyMeta,
        tone: CatchTextTone.secondary,
        align: TextAlign.end,
      ),
    );
  }
}

/// A message this guest received that nobody typed into their conversation:
/// one sent to a whole group, or one a rule sent. An outline, with a line
/// above saying which.
///
/// Not drawn in a conversation yet: the app cannot read which of these a
/// guest received.
class HostReceivedMessageBubble extends StatelessWidget {
  const HostReceivedMessageBubble.toGroup({
    super.key,
    required this.text,
    required this.at,
    required int this.guests,
  }) : rule = null;

  const HostReceivedMessageBubble.automatic({
    super.key,
    required this.text,
    required this.at,
    required String this.rule,
  }) : guests = null;

  final String text;
  final DateTime at;

  /// How many guests it went to.
  final int? guests;

  /// The rule that sent it.
  final String? rule;

  @override
  Widget build(BuildContext context) => CatchChatBubble(
    text: text,
    variant: CatchChatBubbleVariant.mine,
    outlined: true,
    label: switch (rule) {
      final rule? => context.l10n.hostMessagesAutomatic(rule: rule),
      null => context.l10n.hostMessagesSentToAll(count: guests!),
    },
    time: AppTimeFormatters.time(at),
  );
}

/// The thread's name: "Tuesday Trivia Night · guests", the saved audience,
/// or Followers.
String hostGroupThreadTitle(
  AppLocalizations l10n,
  HostGroupThread thread,
) => switch (thread.audience) {
  HostGroupAudience.guests => l10n.hostMessagesGroupGuests(event: thread.name),
  HostGroupAudience.waitlist => l10n.hostMessagesGroupWaitlist(
    event: thread.name,
  ),
  HostGroupAudience.everyone => l10n.hostMessagesGroupEveryone(
    event: thread.name,
  ),
  HostGroupAudience.savedAudience || HostGroupAudience.campaign => thread.name,
  HostGroupAudience.followers => l10n.hostsHostOrganizerLabelMembers,
};

/// "You: " and the words, or what was sent when the words cannot be read.
String hostGroupMessageSummary(
  AppLocalizations l10n,
  HostGroupMessage message,
) {
  if (message.text case final text?) {
    return l10n.hostMessagesGroupYou(text: text);
  }
  return switch (message.kind) {
    HostGroupMessageKind.announcement => l10n.hostMessagesGroupAnnouncement,
    HostGroupMessageKind.update => l10n.hostMessagesGroupUpdate,
    HostGroupMessageKind.campaign when message.draft =>
      l10n.hostMessagesGroupCampaignDraft(name: message.name ?? ''),
    HostGroupMessageKind.campaign => l10n.hostMessagesGroupCampaign(
      name: message.name ?? '',
    ),
  };
}

/// When it went out and how it landed, from the counts that exist: "5:30 PM
/// · Delivered to 27 of 28 · 19 read".
String hostGroupMessageDelivery(
  AppLocalizations l10n,
  HostGroupMessage message,
) {
  final people = message.people;
  final delivered = message.delivered;
  final read = message.read;
  return [
    AppTimeFormatters.time(message.at),
    if (message.draft)
      if (people != null) l10n.hostSendsRecipients(count: people),
    if (!message.draft && people != null)
      delivered == null
          ? l10n.hostMessagesGroupSentTo(count: people)
          : l10n.hostMessagesGroupDelivered(
              delivered: '$delivered',
              total: '$people',
            ),
    if (read != null) l10n.hostMessagesGroupRead(count: '$read'),
    if (message.needsAttention) l10n.hostSendsPartial,
  ].join(' · ');
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
