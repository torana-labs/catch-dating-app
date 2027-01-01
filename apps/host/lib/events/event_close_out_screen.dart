import 'dart:async';

import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/events/event_close_out_body.dart';
import 'package:catch_host_app/events/event_close_out_commands_controller.dart';
import 'package:catch_host_app/events/event_close_out_controller.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_attendance_report_repository.dart';
import 'package:catch_live/data/event_close_out_repository.dart';
import 'package:catch_live/domain/event_attendance_report.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Close out the night: who came of who booked, Came or Didn't come for
/// each booked guest nobody checked in, and the after-closing switches,
/// with Close out and Later in the dock.
///
/// It watches [hostEventCloseOutControllerProvider]. Came checks the guest
/// in through the attendance outbox, as the door does; Didn't come records
/// a no-show through `recordEventNoShow` (or undoes a check-in made here).
/// The switches save through `setEventCloseOut` (the thank-you is an event
/// moment). Later leaves without saving.
class HostEventCloseOutScreen extends ConsumerStatefulWidget {
  const HostEventCloseOutScreen({super.key, required this.request});

  final HostEventRequest request;

  @override
  ConsumerState<HostEventCloseOutScreen> createState() =>
      _HostEventCloseOutScreenState();
}

class _HostEventCloseOutScreenState
    extends ConsumerState<HostEventCloseOutScreen> {
  final Map<String, bool> _marks = {};
  final Map<HostEventCloseOutOption, bool> _changed = {};

  /// One request id per close-out, so a retry cannot apply it twice.
  String? _requestId;

  static final List<Mutation<dynamic>> _markMutations = [
    HostEventCommands.attendanceMutation,
    HostEventCloseOutCommands.noShowMutation,
  ];

  /// Why the last guest could not be marked as not coming, which is an answer
  /// and not a failure.
  String? _refused;

  /// One operation id per guest's no-show until it lands, so a retry
  /// replays rather than records twice.
  final Map<String, String> _noShowOperations = {};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final request = widget.request;
    final state = ref.watch(hostEventCloseOutControllerProvider(request));
    final closeOut = ref.watch(HostEventCloseOutCommands.closeOutMutation);
    keepNewestMutationFailure(ref, _markMutations);
    final markFailure = [
      for (final mutation in _markMutations)
        failedMutationError(ref.watch(mutation)),
    ].nonNulls.firstOrNull;
    final options = {...state.options, ..._changed};
    final ready = state.status == HostEventCloseOutStatus.ready;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-close-out-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          title: l10n.hostEventsCloseOutTitle,
          kicker: state.eventTitle,
        ),
        body: HostEventCloseOutBody(
          state: state,
          marks: _marks,
          onMark: _mark,
          problem: switch ((markFailure, _refused)) {
            (final error?, _) => CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-event-close-out-mark-failed'),
              context: AppErrorContext.event,
            ),
            (null, final refused?) => CatchNotice.inline(
              key: const ValueKey<String>('host-event-close-out-mark-refused'),
              tone: CatchNoticeTone.warning,
              body: refused,
            ),
            (null, null) => null,
          },
          onRetry: () {
            ref.invalidate(watchEventProvider(request.eventId));
            ref.invalidate(watchEventAttendeesProvider(request.eventId));
            ref.invalidate(watchEventCloseOutProvider(request.eventId));
            ref.invalidate(watchEventAttendanceReportProvider(request.eventId));
          },
          options: options,
          onOption: ready
              ? (option, on) => setState(() {
                  _changed[option] = on;
                  _requestId = null;
                })
              : null,
        ),
        dock: !ready
            ? null
            : CatchDock(
                header: switch (failedMutationError(closeOut)) {
                  null => null,
                  final error => CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                },
                primary: CatchDockAction(
                  label: l10n.hostEventsCloseOutConfirm,
                  loading: closeOut.isPending,
                  onPressed: !state.closeOutRead.hasData
                      ? null
                      : () => unawaited(_closeOut(state, options)),
                ),
                secondary: CatchDockAction(
                  label: l10n.hostEventsCloseOutLater,
                  onPressed: () => hostWorkspaceBack(context),
                ),
              ),
      ),
    );
  }

  Future<void> _closeOut(
    HostEventCloseOutState state,
    Map<HostEventCloseOutOption, bool> options,
  ) async {
    final organizerId = state.organizerId;
    if (organizerId == null) return;
    final saved = context.l10n.hostEventsCloseOutSaved;
    final requestId = _requestId ??= hostEventRequestId();
    try {
      await HostEventCloseOutCommands.closeOutMutation.run(
        ref,
        (tx) => tx
            .get(hostEventCloseOutCommandsProvider.notifier)
            .closeOut(
              organizerId: organizerId,
              eventId: widget.request.eventId,
              requestId: requestId,
              expectedRevision: state.closeOut.revision,
              thankYou: options[HostEventCloseOutOption.thankYou] ?? false,
              openStayInTouchPicks:
                  options[HostEventCloseOutOption.stayInTouchPicks] ?? false,
              noShowNote: options[HostEventCloseOutOption.noShowNote] ?? false,
            ),
      );
    } on Object {
      // The mutation's error stands over the button.
      return;
    }
    if (!mounted) return;
    setState(() {
      _changed.clear();
      _requestId = null;
    });
    showCatchNotice(context, saved);
  }

  void _mark(EventAttendee attendee, bool came) {
    for (final mutation in _markMutations) {
      mutation.reset(ref);
    }
    setState(() {
      _marks[attendee.id] = came;
      _refused = null;
    });
    if (!came && attendee.status != EventAttendeeStatus.checkedIn) {
      unawaited(_recordNoShow(attendee));
      return;
    }
    unawaited(
      HostEventCommands.attendanceMutation
          .run(
            ref,
            (tx) => tx
                .get(hostEventCommandsProvider.notifier)
                .setAttendance(attendee: attendee, came: came),
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  Future<void> _recordNoShow(EventAttendee attendee) async {
    final organizerId = widget.request.organizerId;
    final l10n = context.l10n;
    final operationId = _noShowOperations[attendee.id] ??= hostEventRequestId();
    final EventNoShowOutcome outcome;
    try {
      outcome = await HostEventCloseOutCommands.noShowMutation.run(
        ref,
        (tx) => tx
            .get(hostEventCloseOutCommandsProvider.notifier)
            .recordNoShow(
              organizerId: organizerId,
              eventId: widget.request.eventId,
              attendeeId: attendee.id,
              operationId: operationId,
            ),
      );
    } on Object {
      // The mutation's error stands over the guests; the mark is not kept.
      if (mounted) setState(() => _marks.remove(attendee.id));
      return;
    }
    _noShowOperations.remove(attendee.id);
    if (!mounted) return;
    final notice = switch (outcome) {
      EventNoShowOutcome.recorded || EventNoShowOutcome.alreadyRecorded => null,
      EventNoShowOutcome.notFinished => l10n.hostEventsCloseOutNoShowTooEarly,
      EventNoShowOutcome.attended || EventNoShowOutcome.notExpected =>
        l10n.hostEventsCloseOutNoShowUnavailable,
    };
    if (notice == null) return;
    setState(() {
      _marks.remove(attendee.id);
      _refused = notice;
    });
  }
}
