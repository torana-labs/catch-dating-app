import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/group_thread_body.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/parts/group_thread_row.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/parts/messaging_thread_row.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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
    // No search or filter over a list that has never had anything in it.
    final nothing =
        state.status == HostMessagesStatus.ready &&
        program == null &&
        state.threads.isEmpty &&
        state.groups.isEmpty &&
        state.filtersOn == 0 &&
        state.query.trim().isEmpty &&
        !state.partial &&
        [
          state.moreCatch,
          state.moreWhatsapp,
          state.moreSends,
        ].every((more) => more == HostMessagesMore.none);
    final Widget threads = switch (state.status) {
      HostMessagesStatus.loading => CatchSkeleton.content(
        child: HostMessagesSection(
          state: hostMessagesSample,
          now: now,
          selectedThreadId: selectedThreadId,
          onOpenThread: onOpenThread,
          onOpenGroup: onOpenGroup,
        ),
      ),
      HostMessagesStatus.error => CatchErrorState(
        title: l10n.hostPeopleMessagesErrorTitle,
        message: l10n.hostPeopleMessagesErrorBody,
        retryLabel: l10n.hostPeopleRetry,
        onRetry: onRetry,
        mode: CatchErrorStateMode.inline,
      ),
      HostMessagesStatus.ready when program != null =>
        program.error != null
            ? CatchErrorState(
                title: l10n.hostInboxProgramPurposeUnresolvedTitle,
                message: l10n.hostPeopleMessagesErrorBody,
                retryLabel: l10n.hostPeopleRetry,
                onRetry: onRetry,
                mode: CatchErrorStateMode.inline,
              )
            : program.loading
            ? CatchSkeleton.content(
                child: HostMessagesSection(
                  state: hostMessagesSample,
                  now: now,
                  selectedThreadId: selectedThreadId,
                  onOpenThread: onOpenThread,
                  onOpenGroup: onOpenGroup,
                ),
              )
            : CatchEmptyState(
                key: const ValueKey<String>('host-messages-programme'),
                icon: CatchIcons.chat,
                title: l10n.hostInboxProgramPurposeUnresolvedTitle,
                message: l10n.hostInboxProgramPurposeUnresolvedBody,
              ),
      HostMessagesStatus.ready when nothing => CatchEmptyState(
        key: const ValueKey<String>('host-messages-none'),
        icon: CatchIcons.chat,
        title: l10n.hostPeopleMessagesEmpty,
        message: l10n.hostPeopleMessagesEmptyBody,
      ),
      HostMessagesStatus.ready => HostMessagesSection(
        state: state,
        now: now,
        selectedThreadId: selectedThreadId,
        onOpenThread: onOpenThread,
        onOpenGroup: onOpenGroup,
      ),
    };
    final ready = state.status == HostMessagesStatus.ready && program == null;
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
      if (ready && state.partial)
        CatchNotice.inline(
          key: const ValueKey<String>('host-messages-partial'),
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.info,
          body: l10n.hostInboxPartialSources,
          actions: [
            if (state.partialFailed)
              CatchNoticeAction.reload(
                label: l10n.sharedActionTryAgain,
                onPressed: onRetry,
              ),
          ],
        ),
      if (ready && state.unclassifiedCount > 0)
        CatchText(
          l10n.hostInboxUnclassified,
          key: const ValueKey<String>('host-messages-unclassified'),
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
        ),
      threads,
      if (ready)
        for (final (source, more, onMore) in [
          ('catch', state.moreCatch, onMoreCatch),
          ('whatsapp', state.moreWhatsapp, onMoreWhatsapp),
          ('sends', state.moreSends, onMoreSends),
        ])
          if (more != HostMessagesMore.none)
            CatchButton(
              key: ValueKey<String>('host-messages-more-$source'),
              label: more == HostMessagesMore.failed
                  ? l10n.sharedActionTryAgain
                  : l10n.hostInboxMoreConversations,
              variant: CatchButtonVariant.secondary,
              status: more == HostMessagesMore.loading
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: more == HostMessagesMore.loading ? null : onMore,
            ),
    ];
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        // The line of filters that are on carries the page's tight gap inside
        // it, above and below its text, so Clear's taller target fits in the
        // gaps instead of adding to them.
        CatchStack(
          gap: CatchStackGap.none,
          align: CatchStackAlign.stretch,
          children: [
            if (onSearch case final search? when !nothing)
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
                  CatchButton.text(
                    key: const ValueKey<String>('host-messages-filters-clear'),
                    label: l10n.hostMessagesFilterClear,
                    tone: CatchButtonTone.neutral,
                    padding: CatchInsets.endTextAction,
                    alignment: AlignmentDirectional.centerEnd,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onPressed: onClearFilters,
                  ),
                ],
              )
            else if (onSearch != null && !nothing)
              gapH16,
            sections.first,
          ],
        ),
        ...sections.skip(1),
      ],
    );
  }
}

/// The conversations, people and groups together, latest first.
class HostMessagesSection extends StatelessWidget {
  const HostMessagesSection({
    super.key,
    required this.state,
    required this.now,
    required this.onOpenThread,
    this.onOpenGroup,
    this.selectedThreadId,
  });

  final HostMessagesState state;
  final DateTime now;
  final ValueChanged<HostMessageThread> onOpenThread;
  final ValueChanged<HostGroupThread>? onOpenGroup;
  final String? selectedThreadId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      empty: hostMessagesEmpty(l10n, state),
      children: [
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
                badge: state.scope?.eventId != null && thread.booked == null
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
                time: AppTimeFormatters.chatTimestamp(
                  group.latest.at,
                  now: now,
                ),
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
      ],
    );
  }
}

/// The empty list's line: for the search, the event, or what is shown.
String hostMessagesEmpty(AppLocalizations l10n, HostMessagesState state) {
  if (state.query.trim().isNotEmpty) {
    return l10n.chatsEmptyStateNoHostSearchResultsTitle;
  }
  final scope = state.scope;
  if (scope?.isGeneral == true) {
    return l10n.hostsHostInboxScreenTitleNoGeneralInquiries;
  }
  if (scope?.eventId != null && state.filter == HostMessagesFilter.all) {
    return l10n.hostsHostInboxScreenTitleNoValue1HaveWritten(
      value1: state.segment == HostInboxAudienceSegment.booked
          ? l10n.hostsHostInboxScreenTitleBookedAttendees
          : l10n.hostsHostInboxScreenTitleProspectiveAttendees,
    );
  }
  return switch (state.filter) {
    HostMessagesFilter.all => l10n.hostPeopleMessagesEmpty,
    HostMessagesFilter.unread => l10n.hostPeopleMessagesEmptyUnread,
    HostMessagesFilter.tonight => l10n.hostPeopleMessagesEmptyTonight,
  };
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
