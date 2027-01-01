import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/parts/host_event_close_out_row.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Close out the night in board order: how many came of how many booked,
/// why it matters, each booked guest nobody checked in with Came and
/// Didn't come, the attendance report and the after-closing switches. A
/// guest recorded as not coming shows Didn't come on every visit.
class HostEventCloseOutBody extends StatelessWidget {
  const HostEventCloseOutBody({
    super.key,
    required this.state,
    required this.marks,
    required this.onMark,
    required this.onRetry,
    this.options = const <HostEventCloseOutOption, bool>{},
    this.onOption,
    this.problems = const {},
  });

  final HostEventCloseOutState state;

  /// What the host marked on this visit: true for Came, false for Didn't
  /// come. A guest marked Came stays in the list once checked in.
  final Map<String, bool> marks;
  final void Function(EventAttendee attendee, bool came) onMark;
  final VoidCallback onRetry;

  /// The after-closing switches as the host has them now, saved or not.
  final Map<HostEventCloseOutOption, bool> options;

  /// Flips an after-closing switch; null hides the switches.
  final void Function(HostEventCloseOutOption option, bool on)? onOption;

  /// Why the last mark was not kept; it stands over the guests.
  final Map<String, Widget> problems;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostEventCloseOutState>(
      data: switch (state.status) {
        HostEventCloseOutStatus.loading => const CatchData.loading(),
        HostEventCloseOutStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        ),
        HostEventCloseOutStatus.ready => CatchData.ready(state),
      },
      sample: const HostEventCloseOutState(
        status: HostEventCloseOutStatus.ready,
        came: 18,
        booked: 24,
      ),
      sectionsBuilder: (state) {
        final rows = <EventAttendee>[
          ...state.unchecked,
          ...state.checked.where((attendee) => marks.containsKey(attendee.id)),
        ]..sort((a, b) => a.searchName.compareTo(b.searchName));
        final open = state.unchecked
            .where(
              (attendee) =>
                  !marks.containsKey(attendee.id) &&
                  !state.recordedNoShow(attendee),
            )
            .length;
        final report = state.report;
        return [
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                align: CatchStackAlign.end,
                wrap: true,
                children: [
                  CatchText(
                    l10n.hostEventsCloseOutCameCount(count: state.came),
                    variant: CatchTextVariant.displayTitle,
                  ),
                  CatchText(
                    l10n.hostEventsCloseOutOfBooked(count: state.booked),
                    tone: CatchTextTone.secondary,
                  ),
                ],
              ),
              CatchText(
                open == 0
                    ? l10n.hostEventsCloseOutAllDone
                    : l10n.hostEventsCloseOutWhy(count: open),
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostEventsCloseOutNotCheckedIn,
            empty: l10n.hostEventsCloseOutEmpty,
            children: [
              for (final attendee in rows) ...[
                ?problems[attendee.id],
                HostEventCloseOutRow(
                  key: ValueKey<String>('host-event-close-out-${attendee.id}'),
                  attendee: attendee,
                  came: attendee.status == EventAttendeeStatus.checkedIn
                      ? true
                      : marks[attendee.id] ??
                            (state.recordedNoShow(attendee) ? false : null),
                  onMark: (came) => onMark(attendee, came),
                ),
              ],
            ],
          ),
          if (state.reportError case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-event-close-out-report-error'),
              context: AppErrorContext.event,
              onRetry: onRetry,
            ),
          if (report != null)
            CatchSection(
              key: const ValueKey<String>('host-event-close-out-report'),
              title: l10n.hostEventsCloseOutReportTitle,
              children: [
                for (final (label, count) in [
                  (l10n.hostEventsCloseOutReportCame, report.attended),
                  (
                    l10n.hostEventsCloseOutReportNoShows,
                    report.recordedNoShows,
                  ),
                  (l10n.hostEventsCloseOutReportUnmarked, report.unreviewed),
                  (
                    l10n.hostEventsCloseOutReportNotExpected,
                    report.notExpected,
                  ),
                ])
                  CatchFactRow(label: label, value: '$count'),
              ],
            ),
          if (onOption case final onOption?)
            if (!state.closeOutRead.hasData && !state.closeOutRead.hasError)
              EventAssistanceLoadingSection(
                title: l10n.hostEventsCloseOutAfterTitle,
              )
            else
              CatchSection(
                title: l10n.hostEventsCloseOutAfterTitle,
                children: [
                  if (state.closeOutRead.error case final error?
                      when !state.closeOutRead.hasData)
                    CatchLocalizedErrorBanner(
                      error,
                      key: const ValueKey<String>(
                        'host-event-close-out-options-error',
                      ),
                      context: AppErrorContext.event,
                      onRetry: onRetry,
                    )
                  else
                    for (final option in HostEventCloseOutOption.values)
                      HostEventCloseOutOptionRow(
                        key: ValueKey<String>(
                          'host-event-close-out-${option.name}',
                        ),
                        option: option,
                        on: options[option] ?? false,
                        onChanged: (on) => onOption(option, on),
                      ),
                ],
              ),
        ];
      },
    );
  }
}

/// One after-closing switch as a row.
class HostEventCloseOutOptionRow extends StatelessWidget {
  const HostEventCloseOutOptionRow({
    super.key,
    required this.option,
    required this.on,
    required this.onChanged,
  });

  final HostEventCloseOutOption option;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (title, subtitle) = switch (option) {
      HostEventCloseOutOption.thankYou => (
        l10n.hostEventsCloseOutThankYou,
        l10n.hostEventsCloseOutThankYouBody,
      ),
      HostEventCloseOutOption.stayInTouchPicks => (
        l10n.hostEventsCloseOutPicks,
        l10n.hostEventsCloseOutPicksBody,
      ),
      HostEventCloseOutOption.noShowNote => (
        l10n.hostEventsCloseOutNoShows,
        l10n.hostEventsCloseOutNoShowsBody,
      ),
    };
    return CatchSettingRow(
      title: title,
      support: subtitle,
      value: on,
      contractExemption:
          'An after-closing choice saved with close-out, not a form field.',
      onChanged: onChanged,
    );
  }
}
