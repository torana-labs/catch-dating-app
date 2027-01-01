import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_events/parts/host_events_draft_row.dart';
import 'package:catch_events/parts/host_events_event_row.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/widgets/events_programs_section.dart';
import 'package:catch_host_app/events/widgets/host_events_phone_draft_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_function_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One view of the Events screen in board order: on Upcoming everything
/// tonight, the drafts still being set up, this week and each later month,
/// with every program function on its own date, and then the programs; on Past
/// the finished programs and the past events. The screen's header carries the
/// switcher between them.
class HostEventsBody extends StatelessWidget {
  const HostEventsBody({
    super.key,
    required this.state,
    required this.now,
    required this.view,
    required this.onOpenEvent,
    required this.onOpenDraft,
    required this.onOpenPhoneDraft,
    required this.onOpenProgram,
    required this.onOpenFunction,
    required this.onNewProgram,
    required this.onRetry,
    required this.onLoadMorePast,
  });

  final HostEventsState state;

  /// The clock that decides tonight, this week and later.
  final DateTime now;
  final HostEventsView view;
  final ValueChanged<Event> onOpenEvent;
  final ValueChanged<PrivateEventSetupInventoryItem> onOpenDraft;
  final ValueChanged<EventDraft> onOpenPhoneDraft;
  final ValueChanged<OrganizerProgramListRow> onOpenProgram;
  final ValueChanged<HostEventsFunctionEntry> onOpenFunction;

  /// Null for someone who can't change events.
  final VoidCallback? onNewProgram;
  final VoidCallback onRetry;
  final VoidCallback onLoadMorePast;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostEventsStatus.loading:
        return const CatchPageBody.screen(child: _HostEventsLoading());
      case HostEventsStatus.error:
        return CatchPageBody.screen(
          child: CatchErrorState(
            title: l10n.hostEventsErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        );
      case HostEventsStatus.ready:
        break;
    }
    final tonight = state.tonight(now);
    final later = state.later(now);
    // The coming lists in order; drafts go before this week.
    final afterTonight = tonight.isEmpty ? 0 : 1;
    final nothingComing =
        tonight.isEmpty && later.isEmpty && state.thisWeek(now).isEmpty;
    final coming = [
      if (tonight.isNotEmpty)
        (
          title: l10n.hostEventsTonightTitle,
          empty: null,
          group: 'tonight',
          kind: HostEventsRowKind.tonight,
          entries: tonight,
        ),
      (
        // "This week" over a page with no events at all would say too little.
        title: nothingComing ? null : l10n.hostEventsThisWeekTitle,
        empty: nothingComing
            ? l10n.hostEventsUpcomingEmpty
            : l10n.hostEventsThisWeekEmpty,
        group: 'week',
        kind: HostEventsRowKind.coming,
        entries: state.thisWeek(now),
      ),
      for (final group in later)
        (
          title: l10n.hostEventsLaterIn(
            month: EventFormatters.longMonth(group.month),
          ),
          empty: null,
          group: 'later',
          kind: HostEventsRowKind.coming,
          entries: group.entries,
        ),
    ];
    final programs = state.currentPrograms(now);
    final finished = state.pastPrograms(now);
    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          ...switch (view) {
            HostEventsView.upcoming => [
              for (final (index, list) in coming.indexed) ...[
                if (index == afterTonight) ...[
                  if (state.drafts.isNotEmpty ||
                      state.phoneDrafts.isNotEmpty ||
                      state.draftsFailed)
                    CatchSection(
                      title: l10n.hostEventsDraftsTitle,
                      action: state.draftsFailed
                          ? CatchSectionAction(
                              label: l10n.hostEventsRetry,
                              onPressed: onRetry,
                            )
                          : null,
                      empty: l10n.hostEventsDraftsFailed,
                      children: [
                        for (final draft in state.phoneDrafts)
                          HostEventsPhoneDraftRow(
                            key: ValueKey<String>(
                              'host-events-phone-draft-${draft.id}',
                            ),
                            draft: draft,
                            onTap: () => onOpenPhoneDraft(draft),
                          ),
                        for (final item in state.drafts)
                          HostEventsDraftRow(
                            key: ValueKey<String>(
                              'host-events-draft-${item.eventId}',
                            ),
                            item: item,
                            onTap: () => onOpenDraft(item),
                          ),
                      ],
                    ),
                ],
                CatchSection(
                  title: list.title,
                  empty: list.empty,
                  children: [
                    for (final entry in list.entries)
                      switch (entry) {
                        HostEventsEventEntry(:final event) =>
                          HostEventsEventRow(
                            key: ValueKey<String>(
                              'host-events-${list.group}-${event.id}',
                            ),
                            event: event,
                            kind: list.kind,
                            onTap: () => onOpenEvent(event),
                          ),
                        final HostEventsFunctionEntry entry =>
                          HostEventsFunctionRow(
                            key: ValueKey<String>(
                              'host-events-${list.group}-function-'
                              '${entry.function.functionId}',
                            ),
                            program: entry.program,
                            function: entry.function,
                            onTap: () => onOpenFunction(entry),
                          ),
                      },
                  ],
                ),
              ],
              if (programs.isNotEmpty)
                HostEventsProgramsSection(
                  programs: programs,
                  onOpen: onOpenProgram,
                  onNew: onNewProgram,
                )
              else if (onNewProgram != null)
                // No heading over nothing: the offer to start one is a row.
                CatchSection(
                  children: [
                    CatchLinkRow(
                      key: const ValueKey<String>('host-events-new-program'),
                      title: l10n.hostEventsNewProgram,
                      support: l10n.hostEventsNewProgramNote,
                      onTap: onNewProgram,
                    ),
                  ],
                ),
            ],
            HostEventsView.past => [
              if (finished.isNotEmpty)
                HostEventsProgramsSection(
                  programs: finished,
                  onOpen: onOpenProgram,
                ),
              CatchStack(
                gap: CatchStackGap.g16,
                children: [
                  CatchSection(
                    title: l10n.hostEventsTabPast,
                    note: state.historyLoading
                        ? l10n.hostEventsStillLoading
                        : null,
                    action: state.historyFailed
                        ? CatchSectionAction(
                            label: l10n.hostEventsRetry,
                            onPressed: onRetry,
                          )
                        : null,
                    empty: state.historyLoading
                        ? null
                        : state.historyFailed
                        ? l10n.hostEventsHistoryFailed
                        : l10n.hostEventsPastEmpty,
                    children: [
                      for (final event in state.past)
                        HostEventsEventRow(
                          key: ValueKey<String>('host-events-past-${event.id}'),
                          event: event,
                          kind: HostEventsRowKind.past,
                          onTap: () => onOpenEvent(event),
                        ),
                    ],
                  ),
                  if (state.pastHasMore)
                    CatchButton(
                      label: l10n.hostEventOfferLoadMoreEvents,
                      variant: CatchButtonVariant.secondary,
                      status: state.pastLoadingMore
                          ? CatchButtonStatus.loading
                          : CatchButtonStatus.idle,
                      fullWidth: true,
                      onPressed: state.pastLoadingMore ? null : onLoadMorePast,
                    ),
                  if (state.pastLoadMoreFailed)
                    CatchNotice.inline(
                      body: l10n.hostFormsLoadMoreFailed,
                      tone: CatchNoticeTone.danger,
                      actions: [
                        CatchNoticeAction.reload(
                          label: l10n.hostEventsRetry,
                          onPressed: onLoadMorePast,
                        ),
                      ],
                    ),
                ],
              ),
            ],
          },
        ],
      ),
    );
  }
}

/// The loading shape: two sections of event rows, drawn from the real
/// components.
class _HostEventsLoading extends StatelessWidget {
  const _HostEventsLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const row = CatchIndexRow(
      title: CatchSkeleton.sampleRecordTitle,
      meta: CatchSkeleton.sampleMetadataText,
      date: CatchIndexRowDate(day: 'Sat', date: '12'),
      onTap: null,
      end: CatchRowEnd.none(),
    );
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchSection(
            title: l10n.hostEventsTonightTitle,
            children: const [row],
          ),
          CatchSection(
            title: l10n.hostEventsThisWeekTitle,
            children: const [row, row],
          ),
        ],
      ),
    );
  }
}
