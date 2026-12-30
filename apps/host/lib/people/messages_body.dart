import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/group_thread_body.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/parts/group_thread_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/parts/messaging_thread_row.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Messages in board order: the name search with its Filter button, the line
/// naming the filters that are on, Booked and Prospective for one event, and
/// the conversations, people and groups together by time, with what the list
/// may be missing and the buttons that load more.
class HostMessagesBody extends StatelessWidget {
  const HostMessagesBody({
    super.key,
    required this.state,
    required this.now,
    required this.onFilters,
    required this.onClearFilters,
    required this.onOpenThread,
    required this.onRetry,
    required this.onNewMessage,
    this.onSegment,
    this.onSearch,
    this.onMoreCatch,
    this.onMoreWhatsapp,
    this.onOpenGroup,
    this.onMoreSends,
    this.selectedThreadId,
  });

  final HostMessagesState state;

  /// The clock the message times read from.
  final DateTime now;

  /// Opens the filter sheet.
  final VoidCallback onFilters;

  /// Turns every filter off.
  final VoidCallback onClearFilters;
  final ValueChanged<HostMessageThread> onOpenThread;
  final VoidCallback onRetry;

  /// Starts the first message, from an empty list.
  final VoidCallback onNewMessage;
  final ValueChanged<HostInboxAudienceSegment>? onSegment;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onMoreCatch;
  final VoidCallback? onMoreWhatsapp;

  /// Opens everything sent to one audience.
  final ValueChanged<HostGroupThread>? onOpenGroup;
  final VoidCallback? onMoreSends;

  /// The conversation open beside the list.
  final String? selectedThreadId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = state.scope;
    final program = state.program;
    final rows = CatchFilled.of([
      for (final (_, row) in [
        for (final thread in state.threads)
          (
            thread.at,
            MessagingThreadRow(
              key: ValueKey<String>('host-message-${thread.personId}'),
              name: thread.name,
              photoUrl: thread.photoUrl,
              preview: thread.preview,
              time: AppTimeFormatters.chatTimestamp(thread.at, now: now),
              badge: scope?.eventId != null && thread.booked == null
                  ? l10n.hostInboxUnknownBooking
                  : thread.tonight
                  ? l10n.hostPeopleMessagesTonight
                  : null,
              unread: thread.unread,
              selected: thread.personId == selectedThreadId,
              onTap: () => onOpenThread(thread),
            ),
          ),
        for (final group in state.groups)
          (
            group.latest.at,
            HostGroupThreadRow(
              key: ValueKey<String>('host-message-${group.id}'),
              name: hostGroupThreadTitle(l10n, group),
              badge: hostGroupThreadKind(l10n, group),
              preview: hostGroupMessageSummary(l10n, group.latest),
              time: AppTimeFormatters.chatTimestamp(group.latest.at, now: now),
              size: switch (group.latest.people) {
                final people? => l10n.hostSendsRecipients(count: people),
                null => null,
              },
              selected: group.id == selectedThreadId,
              onTap: () => onOpenGroup?.call(group),
            ),
          ),
      ]..sort((a, b) => b.$1.compareTo(a.$1)))
        row,
    ]);
    final sources = [
      ('catch', state.moreCatch, onMoreCatch),
      ('whatsapp', state.moreWhatsapp, onMoreWhatsapp),
      ('sends', state.moreSends, onMoreSends),
    ];
    final query = state.query.trim();
    final loadingMore = sources.any(
      (source) => source.$2 == HostMessagesMore.loading,
    );
    // Nothing to list yet, while a source may still hold something.
    final loading =
        state.status == HostMessagesStatus.loading ||
        (program?.loading ?? false) ||
        (state.status == HostMessagesStatus.ready &&
            program == null &&
            rows == null &&
            !state.partialFailed &&
            (state.partialLoading || loadingMore));
    // The filters are what hides every message, and the message says so.
    final clearsFilters =
        !loading &&
        state.status == HostMessagesStatus.ready &&
        program == null &&
        rows == null &&
        !state.partialFailed &&
        !state.canLoadMore &&
        query.isEmpty &&
        state.filter != HostMessagesFilter.unread &&
        state.filtersOn > 0;
    final Widget? message = switch (state.status) {
      _ when loading => null,
      HostMessagesStatus.loading => null,
      HostMessagesStatus.error => CatchLocalizedErrorState(
        state.error ?? StateError('Messages could not be read'),
        title: l10n.hostPeopleMessagesErrorTitle,
        context: AppErrorContext.chat,
        onRetry: onRetry,
      ),
      HostMessagesStatus.ready when program != null => switch (program.error) {
        final error? => CatchLocalizedErrorState(
          error,
          title: l10n.hostPeopleMessagesErrorTitle,
          context: AppErrorContext.chat,
          onRetry: onRetry,
        ),
        null => CatchEmptyState.because(
          CatchEmptyReason.locked(
            title: l10n.emptyMessagesInsideAProgramTitle,
            message: l10n.emptyMessagesInsideAProgramBody,
          ),
          key: const ValueKey<String>('host-messages-programme'),
          icon: CatchIcons.locked,
        ),
      },
      HostMessagesStatus.ready when rows != null => null,
      // A source is missing, so an empty list proves nothing.
      HostMessagesStatus.ready when state.partialFailed =>
        CatchLocalizedErrorState(
          state.error ?? StateError('Some messages could not be read'),
          title: l10n.hostPeopleMessagesErrorTitle,
          context: AppErrorContext.chat,
          onRetry: onRetry,
        ),
      HostMessagesStatus.ready when state.canLoadMore => CatchStatusState(
        icon: CatchIcons.chat,
        title: l10n.emptyPeopleFiltersMoreToCheckTitle,
        action: CatchEmptyAction(
          key: const ValueKey<String>('host-messages-keep-looking'),
          label: l10n.emptyPeopleFiltersMoreToCheckAction,
          onPressed: () {
            for (final (_, more, onMore) in sources) {
              if (more != HostMessagesMore.none) onMore?.call();
            }
          },
        ),
      ),
      HostMessagesStatus.ready when query.isNotEmpty => CatchEmptyState.because(
        CatchEmptyReason.noMatch(
          title: l10n.emptyMessagesSearchWithNoMatchTitle(search: query),
          clear: CatchEmptyAction(
            label: l10n.emptyChatsSearchWithNoMatchAction,
            onPressed: () => onSearch?.call(''),
          ),
        ),
        icon: CatchIcons.search,
      ),
      HostMessagesStatus.ready when state.filter == HostMessagesFilter.unread =>
        CatchEmptyState.because(
          CatchEmptyReason.allClear(title: l10n.emptyMessagesWaitingOnYouTitle),
          icon: CatchIcons.success,
        ),
      HostMessagesStatus.ready when clearsFilters => CatchEmptyState.because(
        CatchEmptyReason.noMatch(
          title: l10n.emptyMessagesFiltersWithNoMatchTitle,
          clear: CatchEmptyAction(
            key: const ValueKey<String>('host-messages-filters-clear'),
            label: l10n.emptyResponsesFilterWithNoMatchAction,
            onPressed: onClearFilters,
          ),
        ),
        icon: CatchIcons.search,
      ),
      HostMessagesStatus.ready => CatchEmptyState.because(
        CatchEmptyReason.firstUse(
          title: l10n.emptyChatsPeopleTitle,
          message: l10n.emptyMessagesBody,
          action: CatchEmptyAction(
            key: const ValueKey<String>('host-messages-new'),
            label: l10n.hostInboxNewMessage,
            onPressed: onNewMessage,
          ),
        ),
        icon: CatchIcons.chat,
      ),
    };
    final ready = state.status == HostMessagesStatus.ready && program == null;
    // There is nothing to search until there is a conversation.
    final searchable =
        !state.firstVisit &&
        (state.status != HostMessagesStatus.error ||
            query.isNotEmpty ||
            state.filtersOn > 0);
    final sections = <Widget>[
      if (ready && scope?.eventId != null && onSegment != null)
        CatchPageTabBar<HostInboxAudienceSegment>.segmented(
          key: const ValueKey<String>('host-messages-segment'),
          selected: state.segment,
          size: CatchPageTabBarSize.sm,
          onChanged: onSegment,
          options: [
            CatchOption<HostInboxAudienceSegment>(
              value: HostInboxAudienceSegment.booked,
              label: switch (state.bookedCount) {
                final count? =>
                  l10n.hostsHostInboxScreenLabelBookedBookedthreadcount(
                    bookedThreadCount: count,
                  ),
                null => l10n.hostInboxBookedStatus,
              },
            ),
            CatchOption<HostInboxAudienceSegment>(
              value: HostInboxAudienceSegment.prospective,
              label: switch (state.prospectiveCount) {
                final count? =>
                  l10n.hostsHostInboxScreenLabelProspectiveProspectivethreadcount(
                    prospectiveThreadCount: count,
                  ),
                null => l10n.hostInboxProspectiveStatus,
              },
            ),
          ],
        ),
      if (rows != null && state.partial)
        CatchNotice.inline(
          key: const ValueKey<String>('host-messages-partial'),
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.info,
          body: l10n.hostInboxPartialSources,
          action: state.partialFailed
              ? CatchNoticeAction(
                  label: l10n.sharedActionTryAgain,
                  onPressed: onRetry,
                )
              : null,
        ),
      if (ready && state.unclassifiedCount > 0)
        CatchText(
          l10n.hostInboxUnclassified,
          key: const ValueKey<String>('host-messages-unclassified'),
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
        ),
      if (loading) const CatchSkeleton.page(CatchSkeletonBlock.rows),
      if (rows != null) ...[
        CatchSection(children: [...rows]),
        for (final (source, more, onMore) in sources)
          if (more == HostMessagesMore.failed)
            CatchSection.failed(
              key: ValueKey<String>('host-messages-more-$source'),
              message: l10n.loadFailedMoreMessages,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onMore,
            )
          else if (more != HostMessagesMore.none)
            CatchButton(
              key: ValueKey<String>('host-messages-more-$source'),
              label: l10n.hostInboxMoreConversations,
              variant: CatchButtonVariant.secondary,
              status: more == HostMessagesMore.loading
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: more == HostMessagesMore.loading ? null : onMore,
            ),
      ],
    ];
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      // Always given, so the search field keeps its place in the tree, and
      // the keyboard, when a message appears under it.
      body: message ?? const SizedBox.shrink(),
      children: [
        // The line of filters that are on carries the page's tight gap inside
        // it, above and below its text, so Clear's taller target fits in the
        // gaps instead of adding to them.
        CatchStack(
          gap: CatchStackGap.none,
          align: CatchStackAlign.stretch,
          children: [
            if (searchable)
              if (onSearch case final search?)
                CatchSearchField(
                  key: const ValueKey<String>('host-messages-search'),
                  copy: catchSearchFieldCopy(l10n),
                  value: state.query,
                  placeholder: l10n.sharedSearchByNameHint,
                  semanticLabel: l10n.sharedSearchByNameHint,
                  contractExemption:
                      'Client-side name filter over the loaded conversations; never persisted.',
                  onChanged: search,
                  filterCount: state.filtersOn,
                  onFilter: onFilters,
                ),
            if (state.filtersOn > 0)
              Row(
                key: const ValueKey<String>('host-messages-filters-on'),
                children: [
                  Expanded(
                    child: Padding(
                      padding: CatchInsets.tileVertical,
                      child: MergeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          spacing: CatchSpacing.s1,
                          children: [
                            CatchText(
                              l10n.hostMessagesFilterShowing,
                              variant: CatchTextVariant.bodySmall,
                              tone: CatchTextTone.secondary,
                            ),
                            Expanded(
                              child: CatchText(
                                [
                                  ?switch (state.filter) {
                                    HostMessagesFilter.all => null,
                                    HostMessagesFilter.unread =>
                                      l10n.hostPeopleMessagesUnread,
                                    HostMessagesFilter.tonight =>
                                      l10n.hostMessagesFilterTonight,
                                  },
                                  if (scope != null)
                                    hostMessagesScopeLabel(l10n, state),
                                ].join(' · '),
                                variant: CatchTextVariant.labelAction,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Its padding is all at the start, so the word ends on the
                  // page's content edge.
                  // The empty message offers it when they hide everything.
                  if (!clearsFilters)
                    CatchButton.text(
                      key: const ValueKey<String>(
                        'host-messages-filters-clear',
                      ),
                      label: l10n.hostMessagesFilterClear,
                      tone: CatchButtonTone.neutral,
                      padding: CatchInsets.endTextAction,
                      alignment: AlignmentDirectional.centerEnd,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onPressed: onClearFilters,
                    ),
                ],
              )
            else if (searchable && onSearch != null)
              gapH16,
            ?sections.firstOrNull,
          ],
        ),
        ...sections.skip(1),
      ],
    );
  }
}

/// The picked event as the filter names it: every event, the event, the program or
/// General inquiries.
String hostMessagesScopeLabel(AppLocalizations l10n, HostMessagesState state) {
  final scope = state.scope;
  if (scope == null) return l10n.hostTodayAllEvents;
  if (scope.isGeneral) {
    return l10n.hostsHostInboxScreenVisiblecopyGeneralInquiries;
  }
  if (scope.programId case final programId?) {
    return state.program?.title ??
        state.scopes.programs
            .where((program) => program.programId == programId)
            .firstOrNull
            ?.title ??
        l10n.hostsHostInboxScreenVisiblecopyProgramGuests;
  }
  return state.scopes.events
          .where((event) => event.id == scope.eventId)
          .firstOrNull
          ?.title ??
      l10n.hostsHostInboxScreenVisiblecopyEventInquiry;
}

/// A scope as a stable key.
String hostMessagesScopeKey(HostInboxScope? scope) => switch (scope?.kind) {
  null => 'all',
  HostInboxScopeKind.general => 'general',
  HostInboxScopeKind.event => 'event:${scope!.eventId}',
  HostInboxScopeKind.program => 'program:${scope!.programId}',
};
