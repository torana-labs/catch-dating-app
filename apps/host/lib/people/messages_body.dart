import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/group_thread_body.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/parts/messaging_thread_row.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Messages in board order: the name search with its Filter button, Booked and
/// Prospective for one event, and the conversations, people and groups together
/// by time. The filters that are on are the list's heading, with Clear; its
/// last row loads more.
class HostMessagesBody extends StatelessWidget {
  const HostMessagesBody({
    super.key,
    required this.state,
    required this.now,
    required this.onFilters,
    required this.onClearFilters,
    required this.onOpenThread,
    required this.onRetry,
    required this.onMore,
    this.onSegment,
    this.onSearch,
    this.onOpenGroup,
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

  /// Loads the next page of every source that has one.
  final VoidCallback onMore;
  final ValueChanged<HostInboxAudienceSegment>? onSegment;
  final ValueChanged<String>? onSearch;

  /// Opens everything sent to one audience.
  final ValueChanged<HostGroupThread>? onOpenGroup;

  /// The conversation open beside the list.
  final String? selectedThreadId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = state.scope;
    final program = state.program;
    final ready = state.status == HostMessagesStatus.ready;
    // One event's conversations split by who is coming.
    final segmented = scope?.eventId != null && onSegment != null;
    // The filters that are on head the list; while there is none, they stand
    // under the search, so Clear works all the same.
    final filters = state.filtersOn == 0
        ? null
        : [
            ?switch (state.filter) {
              HostMessagesFilter.all => null,
              HostMessagesFilter.unread => l10n.hostPeopleMessagesUnread,
              HostMessagesFilter.tonight => l10n.hostMessagesFilterTonight,
            },
            if (scope != null) hostMessagesScopeLabel(l10n, state),
            if (segmented)
              switch (state.segment) {
                HostInboxAudienceSegment.booked => l10n.hostInboxBookedStatus,
                HostInboxAudienceSegment.prospective =>
                  l10n.hostInboxProspectiveStatus,
              },
          ].join(' · ');
    final clear = filters == null
        ? null
        : CatchSectionAction(
            label: l10n.hostMessagesFilterClear,
            onPressed: onClearFilters,
          );
    final listed = ready && program == null;
    final failed = CatchData<HostMessagesState>.failed(
      CatchErrorState(
        title: program?.error == null
            ? l10n.hostPeopleMessagesErrorTitle
            : l10n.hostInboxProgramPurposeUnresolvedTitle,
        message: l10n.hostPeopleMessagesErrorBody,
        retryLabel: l10n.hostPeopleRetry,
        onRetry: onRetry,
      ),
    );
    return CatchDataBody<HostMessagesState>(
      header: state.neverWritten || (onSearch == null && filters == null)
          ? null
          : CatchStack(
              children: [
                if (onSearch case final search?)
                  CatchSearchField(
                    key: const ValueKey<String>('host-messages-search'),
                    value: state.query,
                    placeholder: l10n.sharedSearchByNameHint,
                    semanticLabel: l10n.sharedSearchByNameHint,
                    onChanged: search,
                    filterCount: state.filtersOn,
                    onFilter: onFilters,
                  ),
                if (!listed && filters != null)
                  CatchSection(
                    title: filters,
                    action: clear,
                    children: const [],
                  ),
              ],
            ),
      data: switch (state.status) {
        HostMessagesStatus.error => failed,
        HostMessagesStatus.loading => const CatchData.loading(),
        _ when state.checkingProgram => const CatchData.loading(),
        _ when program?.error != null => failed,
        _ when program != null => CatchData.empty(
          CatchEmptyState(
            key: const ValueKey<String>('host-messages-programme'),
            icon: CatchIcons.chat,
            title: l10n.hostInboxProgramPurposeUnresolvedTitle,
            message: l10n.hostInboxProgramPurposeUnresolvedBody,
          ),
        ),
        _ when state.neverWritten => CatchData.empty(
          CatchEmptyState(
            key: const ValueKey<String>('host-messages-none'),
            icon: CatchIcons.chat,
            title: l10n.hostPeopleMessagesEmpty,
            message: l10n.hostPeopleMessagesEmptyBody,
          ),
        ),
        _ => CatchData.ready(state),
      },
      sample: hostMessagesSample,
      sectionsBuilder: (shown) => [
        if (ready && segmented)
          CatchMetricPicker<HostInboxAudienceSegment>(
            key: const ValueKey<String>('host-messages-segment'),
            selected: state.segment,
            label: l10n.hostPeopleShowLabel,
            onChanged: onSegment,
            options: [
              CatchOption(
                value: HostInboxAudienceSegment.booked,
                label: l10n.hostInboxBookedStatus,
                count: state.bookedCount,
              ),
              CatchOption(
                value: HostInboxAudienceSegment.prospective,
                label: l10n.hostInboxProspectiveStatus,
                count: state.prospectiveCount,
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
        CatchSection(
          title: listed ? filters : null,
          action: listed ? clear : null,
          empty: hostMessagesEmpty(l10n, shown),
          footer: state.unclassifiedCount == 0
              ? null
              : CatchText(
                  l10n.hostInboxUnclassified,
                  key: const ValueKey<String>('host-messages-unclassified'),
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                ),
          more: shown.more == HostMessagesMore.none
              ? null
              : CatchSectionMore(
                  key: const ValueKey<String>('host-messages-more'),
                  label: shown.more == HostMessagesMore.failed
                      ? l10n.sharedActionTryAgain
                      : l10n.hostInboxMoreConversations,
                  status: shown.more == HostMessagesMore.loading
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  error: shown.more == HostMessagesMore.failed
                      ? l10n.hostInboxMoreError
                      : null,
                  onPressed: onMore,
                ),
          children: [
            for (final (_, row) in [
              for (final thread in shown.threads)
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
              for (final group in shown.groups)
                (
                  group.latest.at,
                  // Everything sent to one audience is one row; its badge says
                  // who that is and how many people got the last message.
                  CatchPersonRow(
                    key: ValueKey<String>('host-message-${group.id}'),
                    square: true,
                    name: hostGroupThreadTitle(l10n, group),
                    badge: switch ([
                      ?hostGroupThreadKind(l10n, group),
                      if (group.latest.people case final people?)
                        l10n.hostSendsRecipients(count: people),
                    ]) {
                      [] => null,
                      final who => CatchIndexRowBadge(label: who.join(' · ')),
                    },
                    preview: hostGroupMessageSummary(l10n, group.latest),
                    value: AppTimeFormatters.chatTimestamp(
                      group.latest.at,
                      now: now,
                    ),
                    selected: group.id == selectedThreadId,
                    onTap: () => onOpenGroup?.call(group),
                  ),
                ),
            ]..sort((a, b) => b.$1.compareTo(a.$1)))
              row,
          ],
        ),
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
