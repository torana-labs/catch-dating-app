import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_events/parts/host_events_draft_row.dart';
import 'package:catch_events/parts/host_events_event_row.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/widgets/events_programs_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_function_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One view of the Events screen in board order: on Upcoming everything
/// tonight, the drafts still being set up, the programs, this week and each
/// later month, with every program function on its own date; on Past the
/// finished programs and the past events. The screen's header carries the
/// switcher between them.
class HostEventsBody extends StatelessWidget {
  const HostEventsBody({
    super.key,
    required this.state,
    required this.now,
    required this.view,
    required this.onOpenEvent,
    required this.onOpenDraft,
    required this.onOpenProgram,
    required this.onOpenFunction,
    required this.onNewEvent,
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
  final ValueChanged<HostEventsFunctionEntry> onOpenFunction;

  /// Null for someone who can't change events.
  final VoidCallback? onNewEvent;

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
          child: CatchLocalizedErrorState(
            state.error!,
            context: AppErrorContext.event,
            title: l10n.hostPeopleComposeErrorTitle,
            onRetry: onRetry,
          ),
        );
      case HostEventsStatus.ready:
        break;
    }
    if (view == HostEventsView.upcoming) {
      if (state.undecided) {
        return const CatchPageBody.screen(child: _HostEventsLoading());
      }
      if (state.neverHadAny) {
        return CatchPageBody.screen(
          child: CatchEmptyState.because(switch (onNewEvent) {
            null => CatchEmptyReason.fillsItself(
              title: l10n.emptyEventsTitle,
              message: l10n.emptyEventsBody,
            ),
            final onNewEvent => CatchEmptyReason.firstUse(
              title: l10n.emptyEventsTitle,
              message: l10n.emptyEventsBody,
              action: CatchEmptyAction(
                label: l10n.hostEventsNew,
                onPressed: onNewEvent,
              ),
            ),
          }, icon: CatchIcons.event),
        );
      }
    }
    final tonight = state.tonight(now);
    final later = state.later(now);
    // The coming lists in order; drafts and programs go before this week.
    final afterTonight = tonight.isEmpty ? 0 : 1;
    final coming = [
      if (tonight.isNotEmpty)
        (
          title: l10n.hostEventsTonightTitle,
          whenEmpty: null,
          group: 'tonight',
          kind: HostEventsRowKind.tonight,
          entries: tonight,
        ),
      (
        title: l10n.hostEventsThisWeekTitle,
        whenEmpty: CatchEmptyReason.fillsItself(
          title: later.isEmpty && tonight.isEmpty
              ? l10n.emptyEventsNothingComingUpTitle
              : l10n.emptyTodayThisWeekTitle,
        ),
        group: 'week',
        kind: HostEventsRowKind.coming,
        entries: state.thisWeek(now),
      ),
      for (final group in later)
        (
          title: l10n.hostEventsLaterIn(
            month: EventFormatters.longMonth(group.month),
          ),
          whenEmpty: null,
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
                  if (state.draftsLoading)
                    CatchSection.loading(
                      title: l10n.hostEventsDraftsTitle,
                      rows: 1,
                    )
                  else if (state.draftsFailed)
                    CatchSection.failed(
                      title: l10n.hostEventsDraftsTitle,
                      message: l10n.loadFailedDrafts,
                      retryLabel: l10n.sharedActionTryAgain,
                      onRetry: onRetry,
                    )
                  else if (CatchFilled.of(state.drafts) case final drafts?)
                    CatchSection(
                      title: l10n.hostEventsDraftsTitle,
                      children: [
                        for (final item in drafts)
                          HostEventsDraftRow(
                            key: ValueKey<String>(
                              'host-events-draft-${item.eventId}',
                            ),
                            item: item,
                            onTap: () => onOpenDraft(item),
                          ),
                      ],
                    ),
                  if (programs.isNotEmpty)
                    HostEventsProgramsSection(
                      programs: programs,
                      onOpen: onOpenProgram,
                      onNew: onNewProgram,
                    ),
                ],
                CatchSection(
                  title: list.title,
                  whenEmpty: list.whenEmpty,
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
              // With no program yet the offer to start one comes last, so it
              // never pushes the events down.
              // Programs not read yet, or that could not be, are not none.
              if (state.programsFailed)
                CatchSection.failed(
                  title: l10n.hostEventsProgramsTitle,
                  message: l10n.loadFailedPrograms,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetry,
                )
              else if (state.programs == null)
                CatchSection.loading(
                  title: l10n.hostEventsProgramsTitle,
                  rows: 1,
                )
              else if (programs.isEmpty && onNewProgram != null)
                HostEventsProgramsSection(
                  programs: programs,
                  onOpen: onOpenProgram,
                  onNew: onNewProgram,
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
                  if (state.historyLoading && state.past.isEmpty)
                    CatchSection.loading(title: l10n.hostEventsTabPast, rows: 3)
                  else if (state.historyFailed && state.past.isEmpty)
                    CatchSection.failed(
                      title: l10n.hostEventsTabPast,
                      message: l10n.loadFailedPastEvents,
                      retryLabel: l10n.sharedActionTryAgain,
                      onRetry: onRetry,
                    )
                  else
                    CatchSection(
                      title: l10n.hostEventsTabPast,
                      whenEmpty: CatchEmptyReason.fillsItself(
                        title: l10n.emptyEventsPastTitle,
                      ),
                      children: [
                        for (final event in state.past)
                          HostEventsEventRow(
                            key: ValueKey<String>(
                              'host-events-past-${event.id}',
                            ),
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
