import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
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
    this.lastInbox,
    this.error,
    this.threadError,
    this.selectedThreadId,
    this.busy = false,
  });

  final HostProgramStatus status;

  /// Why the list, or the open conversation, could not be read.
  final Object? error;
  final Object? threadError;

  /// The last list read, for the tabs and their counts while another tab's
  /// list is on its way.
  final ProgramWhatsappInbox? lastInbox;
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

  /// A reply or a hand-over is on its way.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wide = CatchRootScope.sizeClassOf(context) != CatchWindowSize.compact;
    // The counts and the number stay while another tab's list is on its way.
    final known = inbox ?? lastInbox;
    final ready = status == HostProgramStatus.ready && inbox != null;
    final threads = ready ? CatchFilled.of(inbox!.threads) : null;
    final nothingYet = ready && inbox!.needsYou == 0 && inbox!.handled == 0;
    final list = CatchPane(
      child: CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        // A pane keeps the narrow gutters a phone page has.
        padding: wide ? CatchInsets.pageBody : null,
        body: status == HostProgramStatus.error
            ? CatchLocalizedErrorState(
                error ?? status,
                title: l10n.loadFailedMessages,
                onRetry: onRetry,
              )
            : ready && threads == null
            ? CatchEmptyState.because(switch (filter) {
                ProgramWhatsappFilter.needsYou when !nothingYet =>
                  CatchEmptyReason.allClear(
                    title: l10n.emptyLiveNeedsYouNowTitle,
                  ),
                ProgramWhatsappFilter.handled when !nothingYet =>
                  CatchEmptyReason.fillsItself(
                    title: l10n.emptyInboxHandledTitle,
                  ),
                _ => CatchEmptyReason.fillsItself(
                  title: l10n.emptyChatsPeopleTitle,
                  message: l10n.emptyInboxBody,
                ),
              }, icon: CatchIcons.conversations)
            : null,
        children: [
          CatchPaneHeader(
            title: l10n.hostProgramInboxTitle,
            back: CatchTopBarBack(
              label: l10n.hostProgramBackToProgram,
              onPressed: onBack,
            ),
            trailing: CatchIconAction(
              key: const ValueKey<String>('host-programme-inbox-settings'),
              tooltip: l10n.hostProgramInboxSettings,
              variant: CatchIconActionVariant.plain,
              onPressed: onSettings,
              child: CatchIcon(CatchIcons.settings),
            ),
          ),
          // With no message at all there is nothing to sort into tabs.
          if (known != null && !nothingYet)
            CatchPageTabBar<ProgramWhatsappFilter>.segmented(
              selected: filter,
              label: l10n.hostProgramInboxShow,
              size: CatchPageTabBarSize.sm,
              onChanged: onFilter,
              options: [
                CatchOption<ProgramWhatsappFilter>(
                  value: ProgramWhatsappFilter.needsYou,
                  label: l10n.hostProgramInboxSegmentCount(
                    label: l10n.hostProgramInboxNeedsYou,
                    count: known.needsYou,
                  ),
                ),
                CatchOption<ProgramWhatsappFilter>(
                  value: ProgramWhatsappFilter.handled,
                  label: l10n.hostProgramInboxSegmentCount(
                    label: l10n.hostProgramInboxHandled,
                    count: known.handled,
                  ),
                ),
                CatchOption<ProgramWhatsappFilter>(
                  value: ProgramWhatsappFilter.all,
                  label: l10n.hostProgramInboxAll,
                ),
              ],
            ),
          if (known != null && known.sender == null)
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              icon: CatchIcons.chat,
              body: l10n.hostProgramInboxNoNumber,
            ),
          if (status == HostProgramStatus.loading)
            const CatchSkeleton.page(CatchSkeletonBlock.rows),
          if (threads != null) ...[
            CatchSection(
              children: [
                for (final row in threads)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-programme-inbox-thread-${row.threadId}',
                    ),
                    title: row.unknownSender
                        ? l10n.hostProgramInboxUnknownName
                        : row.displayName,
                    subtitle: row.lastMessagePreview,
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.sm,
                      name: row.displayName,
                    ),
                    badge: hostProgramInboxBadge(l10n, row),
                    end: CatchRowEnd.value(
                      AppTimeFormatters.chatTimestamp(
                        row.lastMessageAt,
                        now: now,
                      ),
                    ),
                    selected: row.threadId == selectedThreadId,
                    onTap: () => onSelect(row),
                  ),
              ],
            ),
            CatchText(
              l10n.hostProgramInboxFooter,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ],
      ),
    );
    final selected = selectedThreadId;
    final thread = this.thread;
    final picked = threads
        ?.where((row) => row.threadId == selected)
        .firstOrNull;
    final detail = CatchPane(
      child: selected == null
          ? CatchPageBody.screen(
              padding: wide ? CatchInsets.pageBody : null,
              // Nothing in the list leaves nothing to pick.
              child: threads == null
                  ? const SizedBox.shrink()
                  : CatchEmptyState.because(
                      CatchEmptyReason.pickOne(
                        title:
                            l10n.emptyMessagesOnAWideScreenNothingPickedTitle,
                      ),
                      icon: CatchIcons.conversations,
                    ),
            )
          : threadStatus != HostProgramStatus.ready || thread == null
          ? CatchPageBody.screen(
              gap: CatchPageBodyGap.tight,
              padding: wide ? CatchInsets.pageBody : null,
              body: threadStatus == HostProgramStatus.error
                  ? CatchLocalizedErrorState(
                      threadError ?? threadStatus,
                      title: l10n.loadFailedThisConversation,
                      onRetry: onRetry,
                    )
                  : null,
              children: [
                CatchPaneHeader(
                  title: picked == null
                      ? l10n.hostProgramInboxTitle
                      : picked.unknownSender
                      ? l10n.hostProgramInboxUnknownName
                      : picked.displayName,
                  back: CatchTopBarBack(
                    label: l10n.hostProgramInboxTitle,
                    onPressed: onCloseThread,
                  ),
                ),
                if (threadStatus != HostProgramStatus.error)
                  const CatchSkeleton.page(CatchSkeletonBlock.chat),
              ],
            )
          : CatchPageBody(
              child: HostProgramInboxThreadSection(
                thread: thread,
                cannedReplies: cannedReplies,
                composer: composer,
                now: now,
                busy: busy,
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
    required this.busy,
    required this.onClose,
    required this.onOpenHousehold,
    required this.onHandling,
    required this.onCanned,
    required this.onSavedReplies,
    required this.onSend,
  });

  final ProgramWhatsappThread thread;
  final List<ProgramCannedReply> cannedReplies;
  final TextEditingController composer;
  final DateTime now;
  final bool busy;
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
    final canReply = windowOpen && !summary.unknownSender && !busy;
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
          trailing: CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            children: [
              if (household != null)
                CatchButton(
                  key: const ValueKey<String>(
                    'host-programme-inbox-open-household',
                  ),
                  label: l10n.hostProgramInboxOpenHousehold,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  onPressed: () => onOpenHousehold(household.householdId),
                ),
              if (!summary.unknownSender)
                CatchButton(
                  key: const ValueKey<String>('host-programme-inbox-handling'),
                  label: handBack
                      ? l10n.hostProgramInboxHandBack
                      : l10n.hostProgramInboxTakeOver,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  onPressed: busy
                      ? null
                      : () => onHandling(
                          summary,
                          handBack
                              ? ProgramWhatsappHandledBy.assistant
                              : ProgramWhatsappHandledBy.planner,
                          null,
                        ),
                ),
            ],
          ),
        ),
        if (household != null)
          CatchIndexRow(
            title: guestName,
            subtitle: l10n.hostProgramInboxRepliesFor(
              count: household.guestCount,
            ),
            leading: CatchAvatar.system(
              size: CatchAvatarSize.sm,
              name: guestName,
            ),
            onTap: null,
            end: const CatchRowEnd.none(),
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
            action: summary.unknownSender
                ? null
                : CatchNoticeAction(
                    label: l10n.hostProgramInboxMarkHandled,
                    onPressed: busy
                        ? null
                        : () => onHandling(
                            summary,
                            summary.handledBy,
                            ProgramWhatsappThreadState.handled,
                          ),
                  ),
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
        CatchComposerInput(
          key: const ValueKey<String>('host-programme-inbox-composer'),
          controller: composer,
          placeholder: l10n.hostProgramInboxReplyTo(name: guestName),
          sendLabel: l10n.hostProgramInboxSend,
          onSend: canReply ? onSend : null,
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

/// A thread's list badge: Needs you, Passed to you, Not on the list or
/// Answered.
CatchIndexRowBadge hostProgramInboxBadge(
  AppLocalizations l10n,
  ProgramWhatsappThreadSummary row,
) => switch (row) {
  ProgramWhatsappThreadSummary(unknownSender: true) => CatchIndexRowBadge(
    label: l10n.hostProgramInboxUnknownBadge,
    tone: CatchBadgeTone.info,
  ),
  ProgramWhatsappThreadSummary(state: ProgramWhatsappThreadState.handled) =>
    CatchIndexRowBadge(
      label: l10n.hostProgramInboxAnswered,
      tone: CatchBadgeTone.success,
    ),
  ProgramWhatsappThreadSummary(escalation: final _?) => CatchIndexRowBadge(
    label: l10n.hostProgramInboxPassedBadge,
    tone: CatchBadgeTone.warning,
  ),
  _ => CatchIndexRowBadge(
    label: l10n.hostProgramInboxNeedsYou,
    tone: CatchBadgeTone.warning,
  ),
};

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
