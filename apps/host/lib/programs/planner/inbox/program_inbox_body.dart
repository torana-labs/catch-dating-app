import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Guest messages (RbProgInbox) as a list beside its conversation; on a
/// phone the conversation replaces the list. The list: the pane header
/// with Assistant settings, Needs you | Handled | All and one row per
/// household. The conversation: the household, the messages (the
/// assistant's answers captioned with their language), "Passed to you",
/// saved replies, the composer and the 24-hour window note.
class HostProgramInboxBody extends StatelessWidget {
  const HostProgramInboxBody({
    super.key,
    required this.status,
    required this.inbox,
    required this.filter,
    required this.thread,
    required this.threadStatus,
    required this.cannedReplies,
    required this.composer,
    required this.now,
    required this.onBack,
    required this.onSettings,
    required this.onFilter,
    required this.onSelect,
    required this.onCloseThread,
    required this.onOpenHousehold,
    required this.onHandling,
    required this.onCanned,
    required this.onSavedReplies,
    required this.onSend,
    required this.onRetry,
    this.selectedThreadId,
    this.replying = false,
    this.handing = false,
    this.handlingError,
    this.replyError,
  });

  final HostProgramStatus status;
  final ProgramWhatsappInbox? inbox;
  final ProgramWhatsappFilter filter;
  final String? selectedThreadId;

  /// The open conversation, once loaded.
  final ProgramWhatsappThread? thread;
  final HostProgramStatus threadStatus;
  final List<ProgramCannedReply> cannedReplies;
  final TextEditingController composer;
  final DateTime now;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final ValueChanged<ProgramWhatsappFilter> onFilter;
  final ValueChanged<ProgramWhatsappThreadSummary> onSelect;
  final VoidCallback onCloseThread;
  final ValueChanged<String> onOpenHousehold;

  /// Who answers next, and optionally whether the thread is done.
  final void Function(
    ProgramWhatsappThreadSummary,
    ProgramWhatsappHandledBy,
    ProgramWhatsappThreadState?,
  )
  onHandling;
  final ValueChanged<ProgramCannedReply> onCanned;

  /// Opens the saved replies, to add or change one.
  final VoidCallback onSavedReplies;
  final ValueChanged<String> onSend;
  final VoidCallback onRetry;

  /// A reply is on its way.
  final bool replying;

  /// The conversation is changing hands.
  final bool handing;

  /// Why the conversation did not change hands, said under its title.
  final String? handlingError;

  /// Why the last reply, or marking it handled, failed: said over the box.
  final String? replyError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inbox = this.inbox;
    if (status != HostProgramStatus.ready || inbox == null) {
      return HostProgramStateBody.pane(
        title: l10n.hostProgramInboxTitle,
        status: status,
        onBack: onBack,
        onRetry: onRetry,
      );
    }
    String nameOf(ProgramWhatsappFilter filter) => switch (filter) {
      ProgramWhatsappFilter.needsYou => l10n.hostProgramInboxNeedsYou,
      ProgramWhatsappFilter.handled => l10n.hostProgramInboxHandled,
      ProgramWhatsappFilter.all => l10n.hostProgramInboxAll,
    };
    final list = CatchPane(
      child: CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchPaneHeader(
              title: l10n.hostProgramInboxTitle,
              back: CatchTopBarBack(
                label: l10n.hostProgramBackToProgram,
                onPressed: onBack,
              ),
              actions: [
                CatchIconAction.toolbar(
                  key: const ValueKey<String>('host-programme-inbox-settings'),
                  icon: CatchIcons.settings,
                  tooltip: l10n.hostProgramInboxSettings,
                  onPressed: onSettings,
                ),
              ],
            ),
            CatchMetricPicker<ProgramWhatsappFilter>(
              selected: filter,
              label: l10n.hostProgramInboxShow,
              onChanged: onFilter,
              options: [
                for (final value in ProgramWhatsappFilter.values)
                  CatchOption(
                    value: value,
                    label: nameOf(value),
                    count: switch (value) {
                      ProgramWhatsappFilter.needsYou => inbox.needsYou,
                      ProgramWhatsappFilter.handled => inbox.handled,
                      ProgramWhatsappFilter.all =>
                        inbox.needsYou + inbox.handled,
                    },
                  ),
              ],
            ),
            if (inbox.sender == null)
              CatchNotice.inline(
                tone: CatchNoticeTone.warning,
                icon: CatchIcons.chat,
                body: l10n.hostProgramInboxNoNumber,
              ),
            CatchSection(
              title: nameOf(filter),
              footer: CatchText(
                l10n.hostProgramInboxFooter,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              empty: l10n.hostProgramInboxEmpty,
              children: [
                for (final row in inbox.threads)
                  CatchPersonRow(
                    key: ValueKey<String>(
                      'host-programme-inbox-thread-${row.threadId}',
                    ),
                    name: row.unknownSender
                        ? l10n.hostProgramInboxUnknownName
                        : row.displayName,
                    support: row.lastMessagePreview,
                    badge: hostProgramInboxBadge(l10n, row, filter),
                    value: AppTimeFormatters.chatTimestamp(
                      row.lastMessageAt,
                      now: now,
                    ),
                    selected: row.threadId == selectedThreadId,
                    onTap: () => onSelect(row),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    final selected = selectedThreadId;
    final thread = this.thread;
    final detail = CatchPane(
      child: CatchPageBody(
        child: selected == null
            ? CatchEmptyState(
                icon: CatchIcons.conversations,
                title: l10n.hostProgramInboxPick,
              )
            : threadStatus != HostProgramStatus.ready || thread == null
            ? HostProgramStateBody(status: threadStatus, onRetry: onRetry)
            : HostProgramInboxThreadSection(
                thread: thread,
                cannedReplies: cannedReplies,
                composer: composer,
                now: now,
                replying: replying,
                handing: handing,
                handlingError: handlingError,
                replyError: replyError,
                onClose: onCloseThread,
                onOpenHousehold: onOpenHousehold,
                onHandling: onHandling,
                onCanned: onCanned,
                onSavedReplies: onSavedReplies,
                onSend: onSend,
              ),
      ),
    );
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      detailOpen: selected != null,
      children: [list, detail],
    );
  }
}

/// One conversation: the household, the messages, the hand-over and the
/// composer.
class HostProgramInboxThreadSection extends StatelessWidget {
  const HostProgramInboxThreadSection({
    super.key,
    required this.thread,
    required this.cannedReplies,
    required this.composer,
    required this.now,
    required this.replying,
    required this.handing,
    required this.onClose,
    required this.onOpenHousehold,
    required this.onHandling,
    required this.onCanned,
    required this.onSavedReplies,
    required this.onSend,
    this.handlingError,
    this.replyError,
  });

  final ProgramWhatsappThread thread;
  final List<ProgramCannedReply> cannedReplies;
  final TextEditingController composer;
  final DateTime now;
  final bool replying;
  final bool handing;
  final String? handlingError;
  final String? replyError;
  final VoidCallback onClose;
  final ValueChanged<String> onOpenHousehold;
  final void Function(
    ProgramWhatsappThreadSummary,
    ProgramWhatsappHandledBy,
    ProgramWhatsappThreadState?,
  )
  onHandling;
  final ValueChanged<ProgramCannedReply> onCanned;

  /// Opens the saved replies, to add or change one.
  final VoidCallback onSavedReplies;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final summary = thread.summary;
    final household = thread.household;
    final title = summary.unknownSender
        ? l10n.hostProgramInboxUnknownName
        : summary.displayName;
    final guestName =
        household?.primaryContactName ??
        (summary.unknownSender
            ? l10n.hostProgramInboxUnknownName
            : summary.displayName);
    final windowOpen =
        summary.serviceWindowOpen &&
        now.isBefore(summary.serviceWindowExpiresAt);
    final canReply = windowOpen && !summary.unknownSender;
    final escalation = summary.escalation;
    final handBack = summary.handledBy == ProgramWhatsappHandledBy.planner;
    return CatchStack(
      children: [
        CatchPaneHeader(
          title: title,
          kicker: summary.sideLabel == null
              ? null
              : l10n.hostProgramInboxSide(name: summary.sideLabel!),
          back: CatchTopBarBack(
            label: l10n.hostProgramInboxTitle,
            onPressed: onClose,
          ),
          button: summary.unknownSender
              ? null
              : CatchTopBarAction(
                  key: const ValueKey<String>('host-programme-inbox-handling'),
                  label: handBack
                      ? l10n.hostProgramInboxHandBack
                      : l10n.hostProgramInboxTakeOver,
                  status: handing
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => onHandling(
                    summary,
                    handBack
                        ? ProgramWhatsappHandledBy.assistant
                        : ProgramWhatsappHandledBy.planner,
                    null,
                  ),
                ),
        ),
        if (handlingError case final error?)
          CatchNotice.inline(
            key: const ValueKey<String>('host-programme-inbox-handling-failed'),
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: error,
          ),
        if (household != null)
          CatchPersonRow(
            key: const ValueKey<String>('host-programme-inbox-open-household'),
            name: guestName,
            support: l10n.hostProgramInboxRepliesFor(
              count: household.guestCount,
            ),
            onTap: () => onOpenHousehold(household.householdId),
          ),
        if (thread.truncated)
          CatchText(
            l10n.hostInboxHistoryCoverage,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        for (final message in thread.messages)
          HostProgramInboxMessageBubble(
            message: message,
            guestName: guestName,
            language: summary.language,
          ),
        if (escalation != null &&
            summary.state == ProgramWhatsappThreadState.needsYou)
          CatchNotice.inline(
            key: const ValueKey<String>('host-programme-inbox-passed'),
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.flag,
            title: l10n.hostProgramInboxPassedTitle,
            body: hostProgramInboxEscalationText(l10n, escalation),
            actions: [
              if (!summary.unknownSender)
                CatchNoticeAction(
                  label: l10n.hostProgramInboxMarkHandled,
                  status: handing
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () => onHandling(
                    summary,
                    summary.handledBy,
                    ProgramWhatsappThreadState.handled,
                  ),
                ),
            ],
          ),
        if (canReply)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g6,
            wrap: true,
            children: [
              for (final reply in cannedReplies)
                CatchChip.filter(
                  key: ValueKey<String>(
                    'host-programme-inbox-canned-${reply.cannedReplyId}',
                  ),
                  label: reply.label,
                  size: CatchChipSize.sm,
                  onPressed: () => onCanned(reply),
                ),
              CatchChip.filter(
                key: const ValueKey<String>('host-programme-inbox-saved'),
                label: l10n.hostProgramSavedReplies,
                leading: CatchIcon(CatchIcons.edit),
                size: CatchChipSize.sm,
                onPressed: onSavedReplies,
              ),
            ],
          ),
        if (replyError case final error?)
          CatchNotice.inline(
            key: const ValueKey<String>('host-programme-inbox-reply-failed'),
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: error,
          ),
        CatchComposerInput(
          key: const ValueKey<String>('host-programme-inbox-composer'),
          controller: composer,
          placeholder: l10n.hostProgramInboxReplyTo(name: guestName),
          sendLabel: l10n.hostProgramInboxSend,
          onSend: canReply && !replying && !handing ? onSend : null,
          status: replying
              ? CatchComposerInputStatus.sending
              : CatchComposerInputStatus.ready,
          closedNote: summary.unknownSender
              ? l10n.hostProgramInboxUnknownClosed
              : windowOpen
              ? null
              : l10n.hostProgramInboxWindowClosed,
        ),
        if (windowOpen && !summary.unknownSender)
          CatchText(
            l10n.hostProgramInboxWindowOpen(
              when: AppTimeFormatters.dateTime(summary.serviceWindowExpiresAt),
            ),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}

/// One message bubble, with the assistant's or planner's caption.
class HostProgramInboxMessageBubble extends StatelessWidget {
  const HostProgramInboxMessageBubble({
    super.key,
    required this.message,
    required this.guestName,
    this.language,
  });

  final ProgramWhatsappMessage message;
  final String guestName;

  /// The guest's language, which the assistant answers in.
  final ProgramAssistantLanguage? language;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inbound = message.direction == ProgramWhatsappDirection.inbound;
    final text = message.kind == ProgramWhatsappMessageKind.mediaRef
        ? l10n.hostProgramInboxAttachment
        : message.text ?? '';
    final language = this.language;
    final caption = switch (message.author) {
      ProgramWhatsappAuthor.assistant when language != null =>
        l10n.hostProgramInboxAssistantCaption(
          language: hostProgramInboxLanguageName(l10n, language),
        ),
      ProgramWhatsappAuthor.assistant =>
        l10n.hostProgramInboxAssistantCaptionNoLanguage,
      ProgramWhatsappAuthor.planner when message.authorName != null =>
        l10n.hostProgramInboxPlannerCaption(name: message.authorName!),
      _ => null,
    };
    final bubble = CatchChatBubble(
      key: ValueKey<String>(
        'host-programme-inbox-message-${message.messageId}',
      ),
      text: text,
      variant: inbound
          ? CatchChatBubbleVariant.theirs
          : message.author == ProgramWhatsappAuthor.system
          ? CatchChatBubbleVariant.system
          : CatchChatBubbleVariant.mine,
      time: AppTimeFormatters.time(message.createdAt),
      status: inbound ? null : hostProgramInboxBubbleStatus(message.status),
      author: inbound ? CatchChatAuthor(name: guestName) : null,
    );
    if (caption == null) return bubble;
    return CatchStack(
      gap: CatchStackGap.g4,
      children: [
        bubble,
        CatchText(
          caption,
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
          align: TextAlign.end,
        ),
      ],
    );
  }
}

/// A thread's one badge: someone who is not on the guest list, or, among all
/// conversations, one that still needs an answer.
CatchIndexRowBadge? hostProgramInboxBadge(
  AppLocalizations l10n,
  ProgramWhatsappThreadSummary row,
  ProgramWhatsappFilter filter,
) {
  if (row.unknownSender) {
    return CatchIndexRowBadge(
      label: l10n.hostProgramInboxUnknownBadge,
      tone: CatchBadgeTone.info,
    );
  }
  return filter == ProgramWhatsappFilter.all &&
          row.state == ProgramWhatsappThreadState.needsYou
      ? CatchIndexRowBadge(
          label: l10n.hostProgramInboxNeedsYou,
          tone: CatchBadgeTone.warning,
        )
      : null;
}

/// Why the assistant passed a thread on, in the planner's words.
String hostProgramInboxEscalationText(
  AppLocalizations l10n,
  ProgramWhatsappEscalation escalation,
) => switch (escalation) {
  ProgramWhatsappEscalation.notInFacts => l10n.hostProgramInboxPassedNotInFacts,
  ProgramWhatsappEscalation.askedForPerson => l10n.hostProgramInboxPassedPerson,
  ProgramWhatsappEscalation.media => l10n.hostProgramInboxPassedMedia,
  ProgramWhatsappEscalation.distress => l10n.hostProgramInboxPassedDistressed,
  ProgramWhatsappEscalation.unknownSender => l10n.hostProgramInboxPassedUnknown,
  ProgramWhatsappEscalation.assistantOff => l10n.hostProgramInboxPassedOff,
  ProgramWhatsappEscalation.budgetExhausted =>
    l10n.hostProgramInboxPassedBudget,
  ProgramWhatsappEscalation.outsideWindow => l10n.hostProgramInboxPassedWindow,
  ProgramWhatsappEscalation.giftsOrMoney => l10n.hostProgramInboxPassedMoney,
  ProgramWhatsappEscalation.changeRequest => l10n.hostProgramInboxPassedChange,
  ProgramWhatsappEscalation.plannerHandling =>
    l10n.hostProgramInboxPassedPlanner,
  ProgramWhatsappEscalation.providerError ||
  ProgramWhatsappEscalation.unsafeAnswer ||
  ProgramWhatsappEscalation.factsUnavailable ||
  ProgramWhatsappEscalation.uncertainRetry => l10n.hostProgramInboxPassedOther,
};

CatchChatBubbleStatus? hostProgramInboxBubbleStatus(
  ProgramWhatsappMessageStatus status,
) => switch (status) {
  ProgramWhatsappMessageStatus.pending => CatchChatBubbleStatus.sending,
  ProgramWhatsappMessageStatus.sent ||
  ProgramWhatsappMessageStatus.delivered => CatchChatBubbleStatus.sent,
  ProgramWhatsappMessageStatus.read => CatchChatBubbleStatus.read,
  ProgramWhatsappMessageStatus.failed => CatchChatBubbleStatus.failed,
  _ => null,
};

/// A language's name in the planner's words.
String hostProgramInboxLanguageName(
  AppLocalizations l10n,
  ProgramAssistantLanguage language,
) => switch (language) {
  ProgramAssistantLanguage.en => l10n.hostProgramInboxLanguageEn,
  ProgramAssistantLanguage.hi => l10n.hostProgramInboxLanguageHi,
  ProgramAssistantLanguage.gu => l10n.hostProgramInboxLanguageGu,
  ProgramAssistantLanguage.mr => l10n.hostProgramInboxLanguageMr,
  ProgramAssistantLanguage.ta => l10n.hostProgramInboxLanguageTa,
};
