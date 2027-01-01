import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'events_controller.g.dart';

/// Which organizer the Events tab lists, and the day it treats as today.
@immutable
class HostEventsRequest {
  HostEventsRequest({required this.organizer, required DateTime now})
    : day = DateTime(now.year, now.month, now.day);

  final Organizer organizer;

  String get organizerId => organizer.id;

  /// The start of today: coming events end after it, past events before it.
  final DateTime day;

  @override
  bool operator ==(Object other) =>
      other is HostEventsRequest &&
      other.organizer == organizer &&
      other.day == day;

  @override
  int get hashCode => Object.hash(organizer, day);
}

/// The organizer's programs for the Events tab, live from
/// `organizerProgramViews` with their counts (#2306), archived ones left
/// out; null until they are read, so a failed read never says there are none
/// and never fails Events.
@riverpod
List<OrganizerProgramListRow>? hostEventsPrograms(Ref ref, String organizerId) {
  final rows = catchAsyncStateFromAsyncValue(
    ref.watch(organizerProgramRowsStreamProvider(organizerId)),
  ).value;
  if (rows == null) return null;
  return List<OrganizerProgramListRow>.unmodifiable([
    // The tab lists one page of programs.
    for (final row in rows.take(OrganizerProgramViewsRepository.pageSize))
      if (!row.isArchived) row,
  ]);
}

/// The Events tab: the coming events and the drafts through their
/// listeners, past events through the events read owner, and the
/// programs. The listeners keep Upcoming and the drafts current; the
/// screen calls [refreshHostEventsHistory] when Create or a workspace
/// returns, so an event published or cancelled there moves to Past.
@riverpod
HostEventsState hostEventsController(Ref ref, HostEventsRequest request) {
  final upcomingValue = catchAsyncStateFromAsyncValue(
    ref.watch(
      watchActiveEventsForOrganizerProvider(
        ActiveOrganizerEventsQuery(
          organizerId: request.organizerId,
          day: request.day,
        ),
      ),
    ),
  );
  final upcoming = upcomingValue.value;
  if (upcoming == null) {
    return switch (upcomingValue) {
      CatchAsyncState(:final error?) => HostEventsState(
        status: HostEventsStatus.error,
        error: error,
      ),
      _ => const HostEventsState.loading(),
    };
  }
  final session = catchAsyncStateFromAsyncValue(
    ref.watch(authenticatedSessionProvider),
  ).value;
  final timeline = session == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(
            hostEventsTimelineControllerProvider(_timeline(request, session)),
          ),
        );
  final history = timeline?.value;
  // The first page of history and the pages after it load and fail apart: a
  // failed next page keeps the events already listed.
  final historyRead = history?.historyInitialized ?? false;
  final draftsValue = catchAsyncStateFromAsyncValue(
    ref.watch(hostEventDraftsProvider(request.organizerId, request.day)),
  );
  final drafts = draftsValue.value;
  // The phone's own drafts add to the list. If they cannot be read, the rest
  // of the tab still shows.
  final phoneDrafts = session == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(
            organizerEventDraftsProvider(organizerId: request.organizerId),
          ),
        ).value;
  final programs = ref.watch(hostEventsProgramsProvider(request.organizerId));
  final past = <Event>[...?history?.pastEvents, ...?history?.cancelledEvents]
    ..sort((a, b) => b.startTime.compareTo(a.startTime));
  return HostEventsState(
    status: HostEventsStatus.ready,
    upcoming: upcoming,
    drafts: List.unmodifiable([
      for (final draft in phoneDrafts ?? const <EventDraft>[])
        if (draft.onlyOnPhone) HostTodayPhoneDraft.of(request.organizer, draft),
      for (final item
          in drafts?.events ?? const <PrivateEventSetupInventoryItem>[])
        HostTodayEventDraft(item),
    ]),
    past: List<Event>.unmodifiable(past),
    programs: programs,
    historyLoading:
        history == null && timeline?.error == null ||
        !historyRead && (history?.loadingMorePast ?? false),
    historyFailed:
        timeline?.error != null || !historyRead && history?.pastError != null,
    draftsFailed: draftsValue.error != null && drafts == null,
    pastHasMore: historyRead && history!.hasMoreHistory,
    pastLoadingMore: historyRead && history!.loadingMorePast,
    pastLoadMoreFailed: historyRead && history!.pastError != null,
  );
}

HostEventsTimelineRequest _timeline(
  HostEventsRequest request,
  AuthenticatedSession session,
) => HostEventsTimelineRequest(
  organizerId: request.organizerId,
  sessionBoundary: request.day,
  session: session,
);

/// The commands that start this screen's reads again or read further.
@riverpod
HostEventsReadActions hostEventsReadActions(Ref ref) =>
    HostEventsReadActions(ref);

/// Starts the screen's reads again after a failure, and reads older events.
class HostEventsReadActions {
  HostEventsReadActions(this._ref);

  final Ref _ref;

  /// Reads drafts and past events again, after Create or an event workspace
  /// returns to the tab.
  void refreshHostEventsHistory() =>
      _ref.invalidate(hostEventsTimelineControllerProvider);

  /// Reads the next older past and cancelled events, and again after that
  /// read failed.
  Future<void> loadMorePastEvents(HostEventsRequest request) async {
    final session = catchAsyncStateFromAsyncValue(
      _ref.read(authenticatedSessionProvider),
    ).value;
    if (session == null) return;
    await _ref
        .read(
          hostEventsTimelineControllerProvider(
            _timeline(request, session),
          ).notifier,
        )
        .loadMorePast();
  }

  /// Starts the Events reads again after one failed.
  void retryHostEventsReads(HostEventsRequest request) {
    _ref.invalidate(
      watchActiveEventsForOrganizerProvider(
        ActiveOrganizerEventsQuery(
          organizerId: request.organizerId,
          day: request.day,
        ),
      ),
    );
    _ref.invalidate(hostEventsTimelineControllerProvider);
    _ref.invalidate(hostEventDraftsProvider(request.organizerId, request.day));
    _ref.invalidate(organizerProgramRowsStreamProvider(request.organizerId));
  }
}
