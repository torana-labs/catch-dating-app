import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_events/parts/host_events_draft_row.dart';
import 'package:catch_events/parts/host_events_event_row.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_program_tile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One view of the Events screen in board order: on Upcoming the event
/// tonight, the programs (only when the organizer has one), this week and
/// each later month; on Drafts and Past one list each. The screen's header
/// carries the switcher between them.
class HostEventsBody extends StatelessWidget {
  const HostEventsBody({
    super.key,
    required this.state,
    required this.now,
    required this.view,
    required this.onOpenEvent,
    required this.onOpenDraft,
    required this.onOpenProgram,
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
  final ValueChanged<OrganizerProgramListRow> onOpenProgram;
  final VoidCallback onNewProgram;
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
    final week = state.thisWeek(now);
    final later = state.later(now);
    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          ...switch (view) {
            HostEventsView.upcoming => [
              if (tonight != null)
                CatchSection(
                  title: l10n.hostEventsTonightTitle,
                  children: [
                    HostEventsEventRow(
                      key: ValueKey<String>(
                        'host-events-tonight-${tonight.id}',
                      ),
                      event: tonight,
                      kind: HostEventsRowKind.tonight,
                      onTap: () => onOpenEvent(tonight),
                    ),
                  ],
                ),
              if (state.programs.isNotEmpty)
                Padding(
                  padding: CatchInsets.hostEventsProgramsEnd,
                  child: CatchSection(
                    title: l10n.hostEventsProgramsTitle,
                    action: CatchSectionAction(
                      label: l10n.hostEventsNewProgram,
                      onPressed: onNewProgram,
                    ),
                    dividers: CatchSectionPlacement.none,
                    children: [
                      for (final program in state.programs)
                        HostEventsProgramTile(
                          key: ValueKey<String>(
                            'host-events-programme-${program.programId}',
                          ),
                          program: program,
                          onTap: () => onOpenProgram(program),
                        ),
                    ],
                  ),
                ),
              CatchSection(
                title: l10n.hostEventsThisWeekTitle,
                empty: later.isEmpty && tonight == null
                    ? l10n.hostEventsUpcomingEmpty
                    : l10n.hostEventsThisWeekEmpty,
                children: [
                  for (final event in week)
                    HostEventsEventRow(
                      key: ValueKey<String>('host-events-week-${event.id}'),
                      event: event,
                      kind: HostEventsRowKind.coming,
                      onTap: () => onOpenEvent(event),
                    ),
                ],
              ),
              for (final group in later)
                CatchSection(
                  title: l10n.hostEventsLaterIn(
                    month: EventFormatters.longMonth(group.month),
                  ),
                  children: [
                    for (final event in group.events)
                      HostEventsEventRow(
                        key: ValueKey<String>('host-events-later-${event.id}'),
                        event: event,
                        kind: HostEventsRowKind.coming,
                        onTap: () => onOpenEvent(event),
                      ),
                  ],
                ),
            ],
            HostEventsView.drafts => [
              CatchSection(
                title: l10n.hostEventsTabDrafts,
                note: state.historyLoading ? l10n.hostEventsStillLoading : null,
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
                    : l10n.hostEventsDraftsEmpty,
                children: [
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
            HostEventsView.past => [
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
                      action: CatchNoticeAction(
                        label: l10n.hostEventsRetry,
                        onPressed: onLoadMorePast,
                      ),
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
    final row = CatchIndexRow(
      title: l10n.hostEventsThisWeekTitle,
      meta: l10n.hostEventsStillLoading,
      onTap: null,
      end: const CatchRowEnd.none(),
    );
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchSection(title: l10n.hostEventsTonightTitle, children: [row]),
          CatchSection(
            title: l10n.hostEventsThisWeekTitle,
            children: [row, row],
          ),
        ],
      ),
    );
  }
}
